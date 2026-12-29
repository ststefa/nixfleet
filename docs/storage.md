# Boot and storage

This guide covers boot profiles, release compatibility and disk management, followed by the storage arrangements of individual hosts.

## Boot profiles

Choose a boot profile based on the firmware, kernel and console requirements. Both supplied profiles use systemd-boot with UEFI. The [standard profile](../modules/boot/standard.nix) enables serial login. The [Raspberry profile](../modules/boot/raspberry.nix) selects a board-specific kernel and leaves EFI variables untouched. Keep disk layout and device quirks with the host.

### Changing a bootloader

Preserve the installed loader when [enrolling a host](../hosts/example/README.md). A move from GRUB to systemd-boot needs a separate maintenance window. A routine Comin switch assumes the loader is already installed.

Before migrating, verify UEFI mode, the mounted EFI partition and recovery access. [Pause Comin](deployment.md#local-emergency-changes-without-git) and use a reviewed source checkout. The initial `nixos-rebuild switch --install-bootloader` can change both EFI files and firmware boot order.

Inspect `bootctl status` and `efibootmgr -v` before rebooting. Verify boot, console login and SSH before resuming automation. A working serial login does not guarantee access to the firmware boot menu.

For examples of different boot requirements, compare [a system with a boot-critical SSD](storage.md#boot-critical-storage-on-wy-elo2) and [one with an optional data SSD](storage.md#optional-storage-on-wy-q1rs).

## Keeping a compatible NixOS release on Raspberry Pi

The Raspberry Pi hosts in this fleet boot from USB SSDs with UEFI/ACPI. Their host definitions select NixOS 25.05 for compatibility, using the `nixpkgs-25-05` input. Routine fleet updates leave the base and kernel pinned. Individual packages selected from unstable can still change.

Keep the [boot profile](../modules/boot/raspberry.nix) and host-specific storage settings together. Before experimenting with a newer kernel, record the installed firmware and UEFI settings and prepare a recovery path. The repository alone cannot reconstruct the firmware configuration.

See [raspi-u5mi](../hosts/raspi-u5mi/), [raspi-5zhd](../hosts/raspi-5zhd/) and [wireless credentials](secrets.md#wi-fi-enrollment).

## Add a data disk

Decide whether the host needs the disk to boot or only certain services need it. For example, [wy-elo2](storage.md#boot-critical-storage-on-wy-elo2) needs its SSD for `/nix` and `/var`. [wy-q1rs](storage.md#external-data-ssd) can boot without its logging volume as long as the logging services wait for the mount.

**For an existing filesystem you want to keep, skip initialization.** Declare its mounts by stable identifier. A normal NixOS rebuild applies mount configuration without repartitioning the disk.

### Prepare a new disk

Disk preparation is destructive. The following steps identify the intended device and generate a plan for review before anything is erased.

1. On the host, compare `lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,UUID,MOUNTPOINTS` and `/dev/disk/by-id/` with the physical device. Check existing data on the disk and under the planned mountpoints. Back up anything needed.
2. Use the [standalone data disk](../hosts/wy-q1rs/data-disk.nix) as a template. Include only the new disk in this file and import it into the host. Require the mount for services that would otherwise write to the root filesystem.
3. Run `just eval` and commit locally. Transfer the reviewed commit to a fresh directory on the target before pushing. Run the following from that directory with the actual hostname in place of the placeholder.

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --root-mountpoint / --dry-run \
  './hosts/<hostname>/data-disk.nix'
```

### Verify before erasing

The dry run prints a script path. Inspect the script and recheck the resolved device with `readlink -f` and `lsblk`. Stop if the plan includes any other disk, an active filesystem or data you need.

**Removing `--dry-run` erases the selected disk.** Only repeat the command without that flag after confirming the isolated target. Never substitute the full host flake.

Verify the resulting mounts and filesystems with `findmnt` before publishing. After Comin deploys, confirm the expected mounts and service access again.

## Boot-critical storage on wy-elo2

`wy-elo2` boots from eMMC but needs its SSD for `/nix` and `/var`. The same SSD supplies `/home` and `/data` through bind mounts. Keep the disk available during recovery. See the [mount definitions](../hosts/wy-elo2/filesystems.nix) for the actual UUID and paths.

### Rename the existing base mount without formatting

A mount rename preserves the filesystem and its contents. **Do not format the SSD or switch these mounts on a running system.**

1. Verify the disk identity and existing mounts. Keep a working boot generation and console access available. Check `sudo comin status`, wait for any active deployment and stop `comin.service` before publishing the change.
2. Update the base path and dependent mounts together. Run `just eval`, commit and transfer the reviewed snapshot. Verify the paths in the transferred source. A package diff cannot confirm mount changes.
3. From that source on Elo2, run `sudo nixos-rebuild boot --flake "path:$PWD#wy-elo2"`. Verify the new boot entry and unchanged live mounts. Publish the same commit while Comin is stopped.
4. Reboot and check the SSD, all four bind mounts, existing data and `sudo comin status`. If boot fails, select the previous generation and reconcile Git before allowing another deployment.

## Optional storage on wy-q1rs

`wy-q1rs` runs the [central logging service](opensearch.md). The [system disk](../hosts/wy-q1rs/disk-config.nix) holds the EFI partition and root filesystem. Serial login is available after boot. Verify firmware console redirection separately before relying on serial access to the [boot menu](storage.md#boot-profiles).

### External data SSD

The [external SSD](../hosts/wy-q1rs/data-disk.nix) provides `/data` for OpenSearch and Vector. The host can boot without it. Verify `findmnt /data` before troubleshooting logging services or writing data.

For a replacement disk, follow the [additional-disk procedure](storage.md#add-a-data-disk). **Never run destructive initialization against the full Q1RS flake.** It also includes the internal system disk. Verify the replacement's identity and restore the data from backup.
