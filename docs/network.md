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
modules/common/firewall.nix       # Firewall policy and common ports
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

The firewall and nftables backend are enabled by default for every host. `nixfleet.common.firewall.nftables.enable` defaults to `true`, independently of the network profile. A host can explicitly override this default; see the Example Host. Service-managed openings and the common port policy still use native `networking.firewall` options.

`site/common/firewall.nix` supplies the fleet TCP set `[ 22 80 443 ]`. The standalone module defaults both port sets to `[ ]`. These two fleet lists are real options rather than aliases, so a host can replace the common set without suppressing additive native service contributions:

```nix
nixfleet.common.firewall.allowedTCPPorts = [ 22 443 ];
networking.firewall.allowedTCPPorts = [ 8080 ];
```

The example removes port 80 from the common set and adds port 8080. Service-managed openings, including SSH, collectd's 9103 and comin's 4243, still merge normally. An empty fleet list does not close ports opened by other modules. Use the owning service's settings when changing its port exposure.

Both Pi `firewall.nix` files retain TCP 6443 and UDP 8472 for the existing k3s/flannel policy. These rules are separate from the network profiles; importing a Raspberry network profile does not itself open k3s ports. A host without additional firewall policy can omit its firewall file or leave an empty module.

## Validation

```sh
just eval
just config wy-q1rs systemd.network.networks
just config raspi-u5mi systemd.network.networks
just config wy-q1rs networking.firewall
just config raspi-5zhd nixfleet.services.resolved
```

After deployment, verify interface addressing, routes, DNS and the active nftables ruleset with `sudo nft list ruleset`. A local evaluation checks generated configuration; it does not prove remote connectivity or successful activation.
