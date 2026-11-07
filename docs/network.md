# Network profiles and firewall policy

<!-- TOC -->

- [Shared base and profiles](#shared-base-and-profiles)
- [DNSSEC and nom.cx](#dnssec-and-nomcx)
- [Firewall ownership](#firewall-ownership)
- [Validation](#validation)

<!-- /TOC -->

`mkHost` imports `modules/common/network.nix` and `modules/common/firewall.nix` for all hosts. Each host explicitly imports its own `network.nix`, which selects a native NixOS profile module. There is no class dispatcher or inheritance framework. NixOS merges the profile defaults and host overrides normally.

```text
modules/common/network.nix        # Domain, networkd and dhcpcd defaults
modules/common/firewall.nix       # Firewall policy and common ports
modules/network/standard.nix      # Wyse Ethernet profile
modules/network/raspberry.nix     # Pi Ethernet and wireless profile
modules/services/resolved.nix     # Resolver and fleet-wide DNSSEC exception
hosts/<hostname>/network.nix      # Profile import and interface exceptions
hosts/<hostname>/firewall.nix     # Optional host firewall additions
```

## Shared base and profiles

The base defaults the domain to `heldenzeit.net`, enables systemd-networkd and disables dhcpcd. The exposed domain, `useDHCP`, `useNetworkd` and `dhcpcd.enable` controls are aliases under `nixfleet.common.network`. Interface configuration keeps its native `systemd.network.*` or `networking.wireless.*` names. All profile leaf values are overridable defaults; no architecture or hostname tests select the profile.

| Profile | Hosts | Preserved policy |
| --- | --- | --- |
| `standard.nix` | Both Wyse hosts | Explicit `enp1s0` networkd unit, IPv4 DHCP, IPv6 RA, global `networking.useDHCP = false` |
| `raspberry.nix` | Both Pis | `networking.useNetworkd = true`, `end0` with IPv4 DHCP, IPv6 RA and MTU 1400; wpa_supplicant for `Huuskontor` using `/etc/wireless-secrets.conf` |

U5MI keeps its explicit `wlan0` networkd configuration with `RequiredForOnline = "no"`. 5ZHD keeps the absence of that definition. The existing Pi `networking.useDHCP` values from the generated hardware modules are retained. Wait-online behavior, collectd's `Requires` and `After` dependencies, interface names and wireless secret locations remain unchanged.

For example, `hosts/raspi-u5mi/network.nix` imports the Raspberry profile and adds its `wlan0` definition. A host can override an Ethernet default directly:

```nix
systemd.network.networks.end0.linkConfig.MTUBytes = 1450;
```

For a static IPv4 configuration on a standard-profile host, override the existing network unit rather than adding a second unit matching the same interface:

```nix
systemd.network.networks.enp1s0 = {
  networkConfig = {
    DHCP = "no";
    Gateway = "192.168.11.1";
    DNS = [ "192.168.11.21" ];
  };
  address = [ "192.168.11.31/24" ];
};
```

The static example retains IPv6 router advertisements. Adjust the addresses for the actual host. The [example host network file](../hosts/example/network.nix) contains these commented examples.

## DNSSEC and nom.cx

The internal view of `nom.cx` fails validation against its public DNSSEC chain. The exception now applies globally on all four hosts, independently of their interface names or profile. Other domains retain `allow-downgrade`. Q1RS's former per-link exception is removed in favor of the shared global setting.

On NixOS 26.05, the resolved module defaults `nixfleet.services.resolved.settings.Resolve.DNSSECNegativeTrustAnchors` to `[ "nom.cx" ]`. On pinned NixOS 25.05, the same setting is emitted through the native `extraConfig` option, exposed as `nixfleet.services.resolved.extraConfig`. Its default text is `DNSSECNegativeTrustAnchors=nom.cx`. Replacing that text replaces the fleet fragment; preserve the line when adding other settings. The `dnssec`/`settings.Resolve.DNSSEC` version distinction remains documented in the [option reference](options.md).

## Firewall ownership

The firewall is enabled by default. To preserve existing backends, `nixfleet.common.firewall.nftables.enable` defaults to `false`; Q1RS explicitly selects `true` in its `firewall.nix`. No other host is migrated to nftables by this extraction.

The fleet TCP set defaults to `[ 22 80 443 ]`, and the UDP set to `[ ]`. These two fleet lists are real options rather than aliases, so a host can replace the common set without suppressing additive native service contributions:

```nix
nixfleet.common.firewall.allowedTCPPorts = [ 22 443 ];
networking.firewall.allowedTCPPorts = [ 8080 ];
```

The example removes port 80 from the common set and adds port 8080. Service-managed openings, including SSH, collectd's 9103 and comin's 4243, still merge normally. An empty fleet list does not close ports opened by other modules. Use the owning service's settings when changing its port exposure.

Both Pi `firewall.nix` files retain TCP 6443 and UDP 8472 for the existing k3s/flannel policy. These rules are separate from the network profiles; importing a Raspberry network profile does not itself open k3s ports. Elo2 needs no host firewall file because it currently has no additions to the shared policy.

## Validation

```sh
just eval
just config wy-q1rs systemd.network.networks
just config raspi-u5mi systemd.network.networks
just config wy-q1rs networking.firewall
just config raspi-5zhd nixfleet.services.resolved
```

After deployment, verify interface addressing, routes, DNS and the active firewall backend on each host. A local evaluation checks generated configuration; it does not prove remote connectivity or successful activation. The only intended runtime change in this extraction is the fleet-wide, global `nom.cx` exception.
