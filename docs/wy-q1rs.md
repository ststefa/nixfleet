# wy-q1rs

<!-- TOC -->

- [Configuration aligned with wy-elo2](#configuration-aligned-with-wy-elo2)
- [Network profile](#network-profile)
- [Firewall](#firewall)
- [Host-specific boot and storage](#host-specific-boot-and-storage)
- [Serial console](#serial-console)
- [Source management](#source-management)
- [Alignment validation](#alignment-validation)

<!-- /TOC -->

The Wyse 5070 was installed with NixOS 26.05 on the internal Samsung SSD. SSD boot, serial login, Ethernet and SSH were verified after installation, with no failed systemd units. The installed baseline was `26.05.20261031.fa13731`. Its UEFI entry is `NixOS-boot`.

## Configuration aligned with wy-elo2

The repository configuration now adopts Elo2's server settings:

- User and group `rsq1`, with the existing administrator SSH key and wheel access.
- Passwordless sudo for wheel and a 60-minute authentication timestamp.
- Domain `heldenzeit.net`, locale `en_GB.UTF-8`, German console keymap and Berlin time.
- systemd-networkd on `enp1s0`, IPv4 DHCP, IPv6 router advertisements and resolved with DNSSEC `allow-downgrade`. The LAN view of `nom.cx` now has a global negative trust anchor shared by all hosts, replacing the former per-link exception. Other domains keep their existing DNSSEC policy. dhcpcd is disabled.
- Elo2's system packages, collectd plugins and Prometheus endpoint on TCP 9103,
  locate, and SSH X11 forwarding.
- Native NixOS Atuin configuration, Bash integration and the existing sync endpoint.
  Atuin is selected from the existing pinned unstable input (18.24.2), while the
  rest of the host remains on stable. The module uses that same package for Bash
  integration and the daemon.
- Garbage collection at 04:00. The subsequent comin configuration replaces the
  standalone generation-pruning timer with comin's deployment retention.
- Ten boot menu generations; the repository now selects systemd-boot instead of the originally installed GRUB. See the [one-time migration](boot.md#one-time-q1rs-migration).

The Elo2 alignment was built and activated on Q1RS, and the subsequent reboot, serial login and SSH access were verified. The `rsq1` account uses SSH keys; no password is supplied in Git. The existing mutable root password and root SSH key configuration are preserved.

Both Wyse hosts now disable channel-based automatic upgrades and automatic upgrade reboots in the repository configuration, because deployments use comin and locked flake inputs. Elo2 still requires its initial activation. The repository now prepares comin with automatic per-host key generation and automatic deployment confirmation selected in `hosts/wy-q1rs/default.nix`; see [deployment notes](deployment.md). Its activation and the manual Forgejo deploy-key registration are separate bootstrap steps. The standalone pruning timer is removed when this configuration is activated.

## Network profile

`network.nix` imports `modules/network/standard.nix`; the common network module supplies the domain and backend defaults. Interface overrides belong in the host network file; reusable examples are in the [example host](../hosts/example/README.md). The `nom.cx` exception is now global in the shared resolved module. See [network profiles and firewall policy](network.md).

## Firewall

Q1RS’s `firewall.nix` enables `nixfleet.common.firewall.nftables.enable` to use the native nftables backend for the NixOS firewall. Existing `networking.firewall` port declarations remain in effect, including service-managed port openings. After activation, inspect the generated rules with `sudo nft list ruleset`.

## Host-specific boot and storage

The root and boot filesystems stay on the SSD; Elo2's eMMC root and SSD bind-mount layout are not copied. The 119.2 GiB Samsung SSD is addressed as:

```text
/dev/disk/by-id/ata-SAMSUNG_MZNLN128HAHQ-000H1_S3T8NA1M162975
```

Disko defines a 1 GiB FAT EFI system partition at `/boot` and an ext4 root partition occupying the remaining space. There is no swap partition. The separate 29.1 GiB eMMC is not included. Rebuilding the NixOS configuration does not run Disko's formatting script; do not rerun that destructive script on the installed disk.

`configuration.nix` imports `boot.nix`, `disk-config.nix`, the host network and firewall modules, and the common package module. `boot.nix` imports the standard profile and `hardware-configuration.nix`. The hardware file contains the architecture and the initrd modules retained from the tested installation; it is manually maintained, not a new hardware scan. `default.nix` provides the directory entry point, imports Disko through the flake `inputs` and sets host-specific overrides. The flake imports the shared comin module for all hosts; that module imports the upstream module and owns its package selection through `inputs.comin`.

## Serial console

The repository migration to systemd-boot removes GRUB's serial configuration and retains the custom `serial-getty@ttyS0` service. The service and serial kernel parameters now live together in host `boot.nix`, which imports the standard boot profile. The two kernel parameters configure separate outputs:

- `console=tty0`: local display.
- `console=ttyS0,115200n8`: serial console, placed last to select `/dev/console`.

The original GRUB settings applied to the boot menu, the kernel parameters to kernel output, and the getty service to login. The earlier Elo2 alignment preserved all three. With systemd-boot, boot-menu serial access instead depends on the UEFI console and has not been verified. Kernel output and serial login settings remain unchanged. See [boot configuration and migration](boot.md).

## Source management

The Mac checkout is the editing location. The repository under `/etc/nixos` on the host is the installation snapshot until the GitOps transition is complete. The alignment does not update or activate that snapshot, publish Git changes, or modify the other hosts.

Q1RS intentionally keeps its existing stable lock revision during this alignment. Elo2 was installed through channels and its running system can have a different Nixpkgs revision even when both report release 26.05. Its new flake output uses the same pinned stable input as Q1RS; the initial Elo2 activation has not yet been verified.

## Alignment validation

On 2026-11-07 the flake evaluation, effective option checks and full system build on Q1RS succeeded. The built system is:

```text
/nix/store/wc7377hjdgsis8ab322lhydy3wxbys77-nixos-system-wy-q1rs-26.05.20261031.fa13731
```

The explicit package list matches Elo2. The original root authorized key and serial getty command are retained, and the existing Pi configurations, Elo2 source files and the existing Nixpkgs revisions were left unchanged. Activation and a subsequent reboot of this alignment were verified by the operator. The later comin bootstrap and DNSSEC exception are documented separately in the deployment notes.
