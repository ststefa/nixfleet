# Network and firewall

Select a profile in `network.nix` based on the interfaces the host needs. The [standard profile](../modules/network/standard.nix) configures wired Ethernet. The [Raspberry profile](../modules/network/raspberry.nix) also enables Wi-Fi and uses a lower Ethernet MTU to avoid SSH stalls. Adapt interface names and static addressing in the [host configuration](../hosts/example/network.nix).

Keep console access available when changing networking remotely. Test DNS, Git access and a second SSH session before making a change permanent.

## DNS and DHCP

The fleet uses systemd-networkd and systemd-resolved. DHCP is the only source of search domains. If a short name fails but its fully qualified name works, check the DHCP lease and `resolvectl status`. The host's own domain does not provide a search suffix.

Internal zones that cannot be validated through public DNSSEC use [site exceptions](../site/common/network.nix). If Comin cannot resolve its Git server, check the affected link and query the full name with `resolvectl query` before changing DNS policy.

For a new wireless host, arrange [initial credentials](secrets.md#wi-fi-enrollment) while wired access is still available.

## Firewall ownership

Keep each incoming allowance with the service that needs it. Put shared exceptions in [site policy](../site/common/firewall.nix) and machine-specific allowances in `firewall.nix`. Opening a port and starting a service are separate decisions.

Named rules use nftables. A logged allowance records its rule name, which lets you trace an accepted connection in [central logs](opensearch.md). Logging refused traffic is a separate site decision. Disabling logging on a rule leaves its allowance in effect.

For example, the [OpenSSH module](../modules/services/openssh.nix) derives the named SSH rule from the configured listener ports when connection logging is enabled. Changing the service ports updates the allowance. Opening those ports independently through the native firewall could bypass logging, so the module rejects that combination. See the [host examples](../hosts/example/firewall.nix).

After activation, check listening sockets with `ss -lntup` and the live rules with `sudo nft list ruleset`. Verify reachability from the intended client.
