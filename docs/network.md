# Network profiles and firewall policy

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

<!-- TOC -->

- [Shared base and profiles](#shared-base-and-profiles)
- [DHCP option handling](#dhcp-option-handling)
- [DNSSEC and internal domains](#dnssec-and-internal-domains)
- [Firewall ownership](#firewall-ownership)
- [Validation](#validation)

<!-- /TOC -->

Each host explicitly imports its own `network.nix`, which selects a native NixOS profile module. Both profiles import `modules/network/common.nix` for shared defaults. `mkHost` supplies the independent `modules/common/firewall.nix` module. There is no class dispatcher or inheritance framework. NixOS merges the profile defaults and host overrides normally.

```text
modules/network/common.nix        # Network aliases, networkd and dhcpcd defaults
site/common/network.nix           # Host domain and DNSSEC exceptions
site/common/wireless.nix          # Site WLAN and its secret declaration
modules/common/firewall.nix       # Firewall aliases and backend defaults
modules/common/firewall-rules.nix # Named incoming port allowances
modules/network/standard.nix      # Wyse Ethernet profile
modules/network/raspberry.nix     # Pi Ethernet and wireless profile
modules/services/resolved.nix     # Resolver service and DNSSEC validation mode
hosts/<hostname>/network.nix      # Profile import and interface exceptions
hosts/<hostname>/firewall.nix     # Optional host firewall additions
```

## Shared base and profiles

The base enables systemd-networkd and disables dhcpcd. `site/common/network.nix` supplies the fleet's host domain and DNSSEC exceptions. The exposed domain, `useDHCP`, `useNetworkd` and `dhcpcd.enable` controls are aliases under `nixfleet.common.network`. Interface configuration keeps its native `systemd.network.*` or `networking.wireless.*` names. Profile scalar values are overridable defaults; no architecture or hostname tests select the profile. Both common modules extend the native per-network submodule, so their policies also apply to automatically generated DHCP network definitions without knowing their names.

Search domains come from DHCP. The common network module sets `dhcpV4Config.UseDomains = true` and `dhcpV6Config.UseDomains = true` on every network unit. Networkd normally accepts DNS server addresses while leaving DHCP search-domain use disabled. Enabling it allows systemd-resolved to publish the received search list in its stub `resolv.conf`, so a short name such as `server` can resolve through a DHCP-provided domain such as `example.org`. Nixfleet exposes no static search-domain option and supplies no fixed list. `networking.domain` identifies the host's domain separately from the resolver's learned search list.

After deployment, verify `resolvectl status`, the `search` line in `/etc/resolv.conf`, and `host server` using a short name present in the configured DNS zones. If the link has not renewed its DHCP lease yet, `sudo networkctl renew <interface>` requests a renewal. Both the DHCP server's domain-name and domain-search settings and the options actually received by the client matter. An IPv4 domain-search list is DHCP option 119, while a single domain-name is option 15. If only one search domain appears, check whether the running DHCP server actually sends option 119 in its reply. See [systemd.network](https://www.freedesktop.org/software/systemd/man/latest/systemd.network.html#UseDomains=) for the client policy.

| Profile | Hosts | Preserved policy |
| --- | --- | --- |
| `standard.nix` | Both Wyse hosts | Explicit `enp1s0` networkd unit, IPv4 DHCP, IPv6 RA, global `networking.useDHCP = false` |
| `raspberry.nix` | Both Pis | `networking.useNetworkd = true`, `end0` with IPv4 DHCP, IPv6 RA and MTU 1400; wpa_supplicant for `Huuskontor` using `/etc/wireless-secrets.conf` |

U5MI keeps its explicit `wlan0` networkd configuration with `RequiredForOnline = "no"`. 5ZHD keeps the absence of that definition. The existing Pi `networking.useDHCP` values from the generated hardware modules are retained. Wait-online behavior, collectd's `Requires` and `After` dependencies, interface names and wireless secret locations remain unchanged.

The Raspberry profile enables wireless and selects `/etc/wireless-secrets.conf` as its credential file. `site/common/wireless.nix` supplies the SSID and declares the shared `huuskontor` secret for the [OpenBao secret updater](secrets.md) when wireless is enabled. The file persists across reboots, and WLAN has no dependency on the updater or OpenBao availability. Keep or provision the initial file before relying on WLAN.

For example, `hosts/raspi-u5mi/network.nix` imports the Raspberry profile and adds its `wlan0` definition. A host can override an Ethernet default directly:

```nix
systemd.network.networks.end0.linkConfig.MTUBytes = 1450;
```

For a static IPv4 configuration on a standard-profile host, override the existing network unit rather than adding a second unit matching the same interface:

```nix
systemd.network.networks.enp1s0 = {
  networkConfig = {
    DHCP = "no";
    Gateway = "192.0.2.1";
    DNS = [ "192.0.2.53" ];
  };
  address = [ "192.0.2.10/24" ];
};
```

The static example retains IPv6 router advertisements. Adjust the addresses for the actual host. The [example host network file](../hosts/example/network.nix) contains these commented examples.

## DHCP option handling

Networkd handles each DHCP option according to its own policy. The relevant defaults on both systemd 257 and 260 are:

| Information | Client behavior | Site configuration |
| --- | --- | --- |
| DNS servers, option 6 | `UseDNS=true` | Advertised by DHCP |
| Default gateway and routes, options 3 and 121 | `UseRoutes=true`; `UseGateway` follows it | Gateway advertised; classless route examples commented out |
| Search domains, options 15 and 119 | `UseDomains=false` upstream; enabled by the common module | Advertised by DHCP |
| NTP servers, option 42 | `UseNTP=true`; all hosts enable timesyncd | No NTP server option currently advertised |
| Transient hostname, option 12 | `UseHostname=true` | Static NixOS hostnames configured separately |
| DHCPv4 MTU, option 26 | `UseMTU=false`; an explicit link MTU takes precedence | No MTU option advertised; Pi Ethernet uses 1400 |
| Timezone | `UseTimezone=false` | Site regional module supplies the timezone |

Classless routes supersede the router option when both are received. Supply a default route in the classless route list when that list is intended to carry one. The site's NetBIOS name-server and node-type options belong to NetBIOS clients; nixfleet currently provides no WINS client integration for hostname lookup.

These defaults are documented in [systemd 257](https://www.freedesktop.org/software/systemd/man/257/systemd.network.html) and [systemd 260](https://www.freedesktop.org/software/systemd/man/260/systemd.network.html). No additional DHCP opt-in is configured beyond search-domain use.

## DNSSEC and internal domains

An internal DNS view can fail validation against its public DNSSEC chain. The site policy in `site/common/network.nix` supplies its configured internal-zone exceptions through a default for `networkConfig.DNSSECNegativeTrustAnchors` on every native networkd network definition. The example below uses `example.org` as the internal zone. This covers the profile interfaces, host-specific WLAN definitions and the automatically generated DHCP networks. The exception therefore applies to all networkd-managed DNS interfaces on all four hosts. Other domains retain `allow-downgrade`, and systemd's built-in private-zone exceptions remain intact.

`DNSSECNegativeTrustAnchors=` is a per-interface networkd setting supported on both NixOS releases. It belongs under `systemd.network.networks.<name>.networkConfig`, not in `resolved.conf`. The shared resolved module configures the resolver's DNSSEC mode; the flake imports the site interface policy alongside the network profiles. No global `.negative` file or copied systemd exception list is required. See [systemd.network](https://freedesktop.org/software/systemd/man/latest/systemd.network.html#DNSSECNegativeTrustAnchors=).

Host additions or replacements use native interface options. A normal assignment replaces the default list. Supply the required exception domains for your deployment; for example:

```nix
systemd.network.networks.enp1s0.networkConfig.DNSSECNegativeTrustAnchors = [
  "example.org"
];
```

Additional `systemd.network.networks` definitions inherit the same default, including new wireless or VPN network units. Interfaces managed outside networkd require their own corresponding policy. See the [Example Host network module](../hosts/example/network.nix) for native host overrides.

After deployment, inspect the actual DNS interface and verify resolution:

```sh
resolvectl nta enp1s0
resolvectl query git.example.org
```

If Git access is blocked before the declaration can be deployed, restore it temporarily:

```sh
sudo resolvectl nta enp1s0 example.org
sudo resolvectl flush-caches
resolvectl query git.example.org
sudo comin fetch
```

Use the host's actual DNS interface. The runtime command is a bootstrap aid; the site network policy supplies the persistent setting after activation.

## Firewall ownership

The shared firewall module enables the native NixOS firewall and nftables backend. `modules/common/firewall-rules.nix` implements the named incoming port allowances under `nixfleet.common.firewall.rules`. Each rule produces its own accept verdict and optional log entry through `networking.firewall.extraInputRules`.

Declare a rule where its policy belongs. Shared allowances live in `site/`, service and role modules contribute their own allowances, and host firewall files supply machine-specific rules.

```nix
nixfleet.common.firewall.rules = {
  my_application = {
    allowedTCPPorts = [ 12345 ];
    allowedUDPPorts = [ 12345 ];
    log = true;
  };
  private_application = {
    interfaces = [ "enp1s0" ];
    allowedTCPPortRanges = [{ from = 12000; to = 12010; }];
  };
};
```

Rules default to `enable = true` and `log = true`. Setting `enable = false` removes that allowance. Setting `log = false` generates a counter and accept verdict. Interfaces are exact incoming interface names. An empty interface list applies to all interfaces. TCP and UDP port lists and inclusive ranges use native NixOS types. The generator deduplicates ports and merges overlapping or adjacent intervals within one rule.

Rule names contain 1-64 letters, digits, underscores, dots, colons or hyphens, beginning with a letter, digit or underscore. The name becomes the `RULE` field. Rules are emitted in name order. Overlapping allowances with different names on intersecting interfaces are rejected, giving each managed allowance an unambiguous rule name. Disjoint interfaces or protocols can use the same port under different rule names.

### Shared and service rules

`site/common/firewall.nix` defines `http` for TCP 80 and 443. Other contributions to the same rule name follow normal NixOS merge priorities. Equal-priority lists merge, and a normal-priority definition replaces a `lib.mkDefault` list. The OpenSearch Dashboards contribution uses the same default priority as the site HTTP ports, preserving both ports while deduplicating 443. Hosts can override defaults normally or use `lib.mkForce` when replacing ordinary additive module contributions.

| Rule | Declared by | Ports |
| --- | --- | --- |
| `http` | Site policy and the OpenSearch server role | TCP 80 and 443 in this site |
| `ssh` | OpenSSH integration | `services.openssh.ports` |
| `collectd` | Collectd module | TCP 9103 |
| `comin` | Site Comin policy | `services.comin.exporter.port`, normally TCP 4243 |
| `opensearch_ingest` | OpenSearch server role | Vector TCP port and Syslog TCP/UDP port |
| `kubernetes_api` | Each Pi's `firewall.nix` | TCP 6443 |
| `flannel` | Each Pi's `firewall.nix` | UDP 8472 |

`nixfleet.common.firewall.allowedTCPPorts` and `.allowedUDPPorts` continue to work. They add their ports to the named `common_tcp` and `common_udp` rules. Their standalone defaults are empty. A descriptive rule name gives more specific event attribution.

### Native service integration

The native NixOS firewall emits automatic port accepts before `extraInputRules`. Named rules therefore reject overlapping native `networking.firewall.allowedTCPPorts`, `.allowedUDPPorts` and corresponding ranges, including per-interface allowances. Native interface wildcard patterns are included in overlap detection. Independent native allowances can still coexist with named rules.

`site/services/openssh.nix` enables `nixfleet.services.openssh.logFirewallConnections`. The OpenSSH module sets `services.openssh.openFirewall = lib.mkDefault false` and contributes its ports under `rules.ssh`. The shared generator creates its logged accept rule. Setting the OpenSSH integration option to `false` restores the native automatic port opening. To keep the named SSH rule with logging disabled, set `nixfleet.common.firewall.rules.ssh.log = false`.

The site Comin policy similarly disables the exporter's automatic port opening and contributes `rules.comin`. Use `rules.comin.enable = false` to disable that named allowance. Collectd and OpenSearch contribute named rules directly. The reusable OpenSearch role imports the rule generator explicitly, independently of the site's defaults.

### Firewall events

A named allowance produces a kernel log prefix such as `CHAIN=I ACTION=allow RULE=http`. Vector stores the metadata in `firewall.chain`, `firewall.action` and `firewall.rule`, alongside `host.name`, source and destination IPs and ports. IPv4 and IPv6 use the same inet-family rule. Existing buffered Conntrack events remain parseable during migration.

The rules apply to incoming packets reaching the native `input-allow` chain. Earlier loopback, trusted-interface, temporary-port and established/related rules follow their own logging behavior. The events describe the actual firewall decision. TCP SYN retransmissions and unidirectional UDP traffic can produce repeated log entries. SSH authentication results come from the sshd journal.

`site/common/firewall.nix` also enables native `logRefusedConnections` and `logReversePathDrops`. These retain their native `refused connection:` and `rpfilter drop:` prefixes. The Vector parser recognizes them as firewall events. Per-packet logging through native `logRefusedPackets` is disabled.

Inspect the actual rules and journal, then search Discover.

```sh
sudo nft list chain inet nixos-fw input-allow
sudo journalctl -k --since "5 minutes ago" --grep 'RULE=http|RULE=ssh'
```

```text
firewall.rule: http AND firewall.action: allow
```

For a refused connection test, connect from another machine to a closed TCP port and inspect the target's kernel journal.

```sh
nc -vz -w 2 <target-address> 65123
sudo journalctl -k --since "5 minutes ago" --grep 'refused connection:'
```

## Validation

```sh
just eval
just config wy-q1rs systemd.network.networks
just config raspi-u5mi systemd.network.networks
just config wy-q1rs networking.firewall
just config raspi-5zhd nixfleet.services.resolved
```

After deployment, verify interface addressing, routes, DNS and the active nftables ruleset with `sudo nft list ruleset`. A local evaluation checks generated configuration; it does not prove remote connectivity or successful activation.
