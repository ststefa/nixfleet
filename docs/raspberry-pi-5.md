# Raspberry Pi baseline

Both hosts reported NixOS 25.05 at revision `ac62194c3917d5f474c1a844b6fd6da2db95077d` and running kernel `6.6.51`. Their host `boot.nix` files import `modules/boot/raspberry.nix`, selecting `pkgs.linuxPackages_rpi4` and systemd-boot with EFI variable writes disabled. The shared profile also preserves the cgroup arguments, two-second timeout and additional initrd modules; U5MI's generation limit and 5ZHD's SSD quirks remain local. See [boot profiles](boot.md). Preserve this working boot arrangement during the flake migration.

| Setting | raspi-u5mi | raspi-5zhd |
| --- | --- | --- |
| Local user and group | `miu5` | `hd5z` |
| Boot configuration limit | 20 | 10 |
| Additional root delay | None | `rootdelay=10` |
| USB storage quirk | None | `usb-storage.quirks=152d:0578:u` |
| Explicit networkd configuration for wlan0 | Present | Absent |
| iw from the common package set | Present | Present |
| Channel-based automatic upgrades | Disabled | Disabled |
| comin deployment confirmation | Without confirmation | Without confirmation |
| Automatic garbage collection | Enabled daily at 04:00, seven-day policy | Enabled daily at 04:00, seven-day policy |

Both hosts configure `end0` with MTU 1400 and enable Wi-Fi using an external secrets file. Filesystem UUIDs and generated initrd module lists remain host-specific. Both now import the shared `raspberry.nix` network profile through their host `network.nix`. U5MI retains its explicit `wlan0` unit; 5ZHD retains its absence. k3s/flannel port declarations are kept separately in host `firewall.nix` files. The common network module sets the configured per-link internal-zone DNSSEC exception on all networkd definitions, including WLAN and generated DHCP networks. See [network profiles and firewall policy](network.md).

The shared `modules/common/nix.nix` module now enables automatic GC on both Pis, including U5MI where it was previously disabled. The common daily schedule is 04:00 with persistent timers and `--delete-older-than 7d`. Hosts can override these defaults through `nixfleet.common.nix.gc.*`.

The shared package module preserves the previous Pi package selections and adds `iw` to `raspi-5zhd`. The shared Atuin module selects the existing unstable CLI package and stable Bash hook for Nixpkgs 25.05, preserving the Pi daemon settings. See [Atuin configuration](atuin.md). Nixpkgs pins, state versions and boot configuration remain unchanged. The flake enables comin on both Pis with automatic host-key generation and deployment without confirmation. The previous channel-based upgrade configuration is removed; the shared comin module disables channel-based automatic upgrades. Each Pi still requires an initial activation and manual registration of its own public deploy key in Forgejo before it can pull configuration.

## Firmware inventory still required

The intended setup uses UEFI/ACPI and USB SSDs. The exact installed firmware version, UEFI settings and firmware configuration files have not yet been supplied. The commented experiments in the imported sources are historical notes, not a verified description of the active firmware. Record the actual settings before changing firmware, the kernel or boot configuration.
