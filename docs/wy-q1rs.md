# wy-q1rs

<!-- TOC -->

- [Configuration aligned with wy-elo2](#configuration-aligned-with-wy-elo2)
- [Network profile](#network-profile)
- [Firewall](#firewall)
- [Host-specific boot and storage](#host-specific-boot-and-storage)
- [External data SSD](#external-data-ssd)
- [Central logging](#central-logging)
- [Serial console](#serial-console)
- [Source management](#source-management)
- [Alignment validation](#alignment-validation)

<!-- /TOC -->

The Wyse 5070 was installed with NixOS 26.05 on the internal Samsung SSD. SSD boot, serial login, Ethernet and SSH were verified after installation, with no failed systemd units. The installed baseline was `26.05.20261031.fa13731`. Its UEFI entry is `NixOS-boot`.

## Configuration aligned with wy-elo2

The repository configuration now adopts Elo2's server settings:

- User and group `rsq1`, with the existing administrator SSH key and wheel access.
- Passwordless sudo for wheel and a 60-minute authentication timestamp.
- The centrally configured fleet domain, locale `en_GB.UTF-8`, German console keymap and Berlin time.
- systemd-networkd on `enp1s0`, IPv4 DHCP, IPv6 router advertisements and resolved with DNSSEC `allow-downgrade`. The common network module supplies the configured per-link internal-zone negative trust anchor to the network definitions of both profiles. Other domains keep their existing DNSSEC policy. dhcpcd is disabled.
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

Both Wyse hosts now disable channel-based automatic upgrades and automatic upgrade reboots in the repository configuration, because deployments use comin and locked flake inputs. Elo2 still requires its initial activation. The repository now prepares comin with automatic per-host key generation and deployment without confirmation selected by the shared default; see [deployment notes](deployment.md). Its activation and the manual Forgejo deploy-key registration are separate bootstrap steps. The standalone pruning timer is removed when this configuration is activated.

## Network profile

`network.nix` imports `modules/network/standard.nix`; the common network module supplies the domain and backend defaults. Interface overrides belong in the host network file; reusable examples are in the [example host](../hosts/example/README.md). The internal-zone exception is configured per interface by the shared network profile. See [network profiles and firewall policy](network.md).

## Firewall

The shared firewall module enables nftables for all hosts. Q1RS needs no backend override in its `firewall.nix`. Native `networking.firewall` port declarations remain in effect, including service-managed port openings. After activation, inspect the generated rules with `sudo nft list ruleset`.

## Host-specific boot and storage

The root and boot filesystems stay on the SSD; Elo2's eMMC root and SSD bind-mount layout are not copied. The 119.2 GiB Samsung SSD is addressed as:

```text
/dev/disk/by-id/ata-SAMSUNG_MZNLN128HAHQ-000H1_S3T8NA1M162975
```

Disko defines a 1 GiB FAT EFI system partition at `/boot` and an ext4 root partition occupying the remaining space. There is no swap partition. The separate 29.1 GiB eMMC is not included. Rebuilding the NixOS configuration does not run Disko's formatting script; do not rerun that destructive script on the installed disk.

`configuration.nix` imports `boot.nix`, `disk-config.nix`, the host network and firewall modules, and the common package module. `boot.nix` imports the standard profile and `hardware-configuration.nix`. The hardware file contains the architecture and the initrd modules retained from the tested installation; it is manually maintained, not a new hardware scan. `default.nix` provides the directory entry point, imports Disko through the flake `inputs` and sets host-specific overrides. The flake imports the shared comin module for all hosts; that module imports the upstream module and owns its package selection through `inputs.comin`.

## External data SSD

The 238.5 GiB external SSD is identified by `/dev/disk/by-id/ata-SSD_256GB_2025041501525`, with ATA serial `2025041501525`. Its alternative USB enclosure identifier is `usb-Intenso_Portable_SSD_202504261048D-0:0`; these identifiers referred to the same `/dev/sdb` in the inspected inventory. The old 511 MiB FAT and 238 GiB ext4 partitions may be erased without backup. The internal Samsung SSD and eMMC are not initialization targets.

`data-disk.nix` defines a new GPT with one ext4 partition, mounted at `/.2025041501525`. Its `data/` directory is bind-mounted at `/data`. `/`, `/boot`, `/nix`, `/var` and `/home` retain their current storage. The serial-based Disko name also gives the partition a unique label. `nofail` permits boot without the external disk; services that need `/data` should require that mount before starting.

Follow the [additional-disk procedure](additional-disks.md) to commit the configuration locally, transfer the reviewed snapshot and inspect the standalone script before publishing the deployment. On Q1RS, verify the identity and existing `/data` contents first:

```sh
cd ~/nixfleet-storage
readlink -f /dev/disk/by-id/ata-SSD_256GB_2025041501525
lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,MOUNTPOINTS /dev/disk/by-id/ata-SSD_256GB_2025041501525
findmnt /data
sudo ls -la /data
```

Build and inspect the isolated script using `--dry-run` first. Once its single external target has been confirmed, initialize the SSD with this command, which destroys its existing filesystems:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --root-mountpoint / \
  ./hosts/wy-q1rs/data-disk.nix
```

Do not run the host's full `--flake .#wy-q1rs` Disko plan: it also declares the internal system SSD. After successful initialization, push the configuration and let comin activate the mounts. Verify `findmnt /.2025041501525`, `findmnt /data` and `systemctl --failed`. This documentation and the declaration do not imply that initialization has already taken place.

## Central logging

`logging.nix` enables the OpenSearch server role with Dashboards at `https://osd.heldenzeit.net`, native HTTPS and OpenBao OIDC. OpenSearch data and Vector buffers use `/data`. Certbot on apume uploads certificates as `rsq1`; the host authorizes its public SSH key and prepares the destination permissions. OpenBao provider/client creation remains a manual administrative step. See [OpenSearch logging](opensearch.md) for the exact commands, certificate paths and first-start sequence. The declaration alone does not imply that OIDC or certificate delivery has been completed.

## Serial console

The repository migration to systemd-boot removes GRUB's serial configuration and retains the custom `serial-getty@ttyS0` service. The service and serial kernel parameters now live together in host `boot.nix`, which imports the standard boot profile. The two kernel parameters configure separate outputs:

- `console=tty0`: local display.
- `console=ttyS0,115200n8`: serial console, placed last to select `/dev/console`.

The original GRUB settings applied to the boot menu, the kernel parameters to kernel output, and the getty service to login. The earlier Elo2 alignment preserved all three. With systemd-boot, boot-menu serial access instead depends on the UEFI console and has not been verified. Kernel output and serial login settings remain unchanged. See [boot configuration and migration](boot.md).

## Source management

The Mac checkout is the editing location. The repository under `/etc/nixos` on the host is the installation snapshot until the GitOps transition is complete. The alignment does not update or activate that snapshot, publish Git changes, or modify the other hosts.

Q1RS intentionally keeps its existing stable lock revision during this alignment. Elo2 was installed through channels and its running system can have a different Nixpkgs revision even when both report release 26.05. Its new flake output uses the same pinned stable input as Q1RS; the initial Elo2 activation has not yet been verified.
