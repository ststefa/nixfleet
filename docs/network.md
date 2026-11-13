# Network profiles and firewall policy

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

<!-- TOC -->

- [Shared base and profiles](#shared-base-and-profiles)
- [DNSSEC and internal domains](#dnssec-and-internal-domains)
- [Firewall ownership](#firewall-ownership)
- [Validation](#validation)

<!-- /TOC -->

Each host explicitly imports its own `network.nix`, which selects a native NixOS profile module. Both profiles import `modules/network/common.nix` for shared defaults. `mkHost` supplies the independent `modules/common/firewall.nix` module. There is no class dispatcher or inheritance framework. NixOS merges the profile defaults and host overrides normally.

```text
modules/network/common.nix        # Domain, networkd, dhcpcd and DNSSEC defaults
modules/common/firewall.nix       # Firewall policy and common ports
modules/network/standard.nix      # Wyse Ethernet profile
modules/network/raspberry.nix     # Pi Ethernet and wireless profile
modules/services/resolved.nix     # Resolver service and DNSSEC validation mode
hosts/<hostname>/network.nix      # Profile import and interface exceptions
hosts/<hostname>/firewall.nix     # Optional host firewall additions
```

## Shared base and profiles

The base supplies the configured fleet domain, enables systemd-networkd and disables dhcpcd. The exposed domain, `useDHCP`, `useNetworkd` and `dhcpcd.enable` controls are aliases under `nixfleet.common.network`. Interface configuration keeps its native `systemd.network.*` or `networking.wireless.*` names. Profile scalar values are overridable defaults; no architecture or hostname tests select the profile. The common module extends the native per-network submodule with a DNSSEC exception default, so it also applies to automatically generated DHCP network definitions without knowing their names.

| Profile | Hosts | Preserved policy |
| --- | --- | --- |
| `standard.nix` | Both Wyse hosts | Explicit `enp1s0` networkd unit, IPv4 DHCP, IPv6 RA, global `networking.useDHCP = false` |
| `raspberry.nix` | Both Pis | `networking.useNetworkd = true`, `end0` with IPv4 DHCP, IPv6 RA and MTU 1400; wpa_supplicant for `Huuskontor` using `/etc/wireless-secrets.conf` |

U5MI keeps its explicit `wlan0` networkd configuration with `RequiredForOnline = "no"`. 5ZHD keeps the absence of that definition. The existing Pi `networking.useDHCP` values from the generated hardware modules are retained. Wait-online behavior, collectd's `Requires` and `After` dependencies, interface names and wireless secret locations remain unchanged.

The Raspberry profile declares `/etc/wireless-secrets.conf` for the fleet-wide [OpenBao secret updater](secrets.md), using the shared `huuskontor` secret. The file persists across reboots, and WLAN has no dependency on the updater or OpenBao availability. Keep or provision the initial file before relying on WLAN.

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

## DNSSEC and internal domains

An internal DNS view can fail validation against its public DNSSEC chain. The shared `modules/network/common.nix` module supplies its configured internal-zone exceptions through a default for `networkConfig.DNSSECNegativeTrustAnchors` on every native networkd network definition. The example below uses `example.org` as the internal zone. This covers the profile interfaces, host-specific WLAN definitions and the automatically generated DHCP networks. The exception therefore applies to all networkd-managed DNS interfaces on all four hosts. Other domains retain `allow-downgrade`, and systemd's built-in private-zone exceptions remain intact.

`DNSSECNegativeTrustAnchors=` is a per-interface networkd setting supported on both NixOS releases. It belongs under `systemd.network.networks.<name>.networkConfig`, not in `resolved.conf`. The shared resolved module configures the resolver's DNSSEC mode; the network profiles import the common interface policy. No global `.negative` file or copied systemd exception list is required. See [systemd.network](https://freedesktop.org/software/systemd/man/latest/systemd.network.html#DNSSECNegativeTrustAnchors=).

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

Use the host's actual DNS interface. The runtime command is a bootstrap aid; the network profile supplies the persistent setting after activation.

## Firewall ownership

The firewall and nftables backend are enabled by default for every host. `nixfleet.common.firewall.nftables.enable` defaults to `true`, independently of the network profile. A host can explicitly override this default; see the Example Host. Service-managed openings and the common port policy still use native `networking.firewall` options.

The fleet TCP set defaults to `[ 22 80 443 ]`, and the UDP set to `[ ]`. These two fleet lists are real options rather than aliases, so a host can replace the common set without suppressing additive native service contributions:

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
