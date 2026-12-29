# wy-lsv6 storage and initial installation

The eMMC provides `/` and `/boot`; the internal SSD provides `/nix`, `/var`, `/home` and `/data`. The SSD is mounted at `/.162024800101`, with bind mounts for those four directories. The base mount, `/nix` and `/var` are required for boot. Without the SSD the host cannot boot normally.

The [eMMC definition](disk-config.nix) and [SSD definition](data-disk.nix) are separate files, both imported by the host configuration. The combined Disko plan therefore includes both devices. The device paths are intended identifiers, not proof of the attached disks. Verify both on the actual machine before proceeding. Initialization destroys their current contents.

Use the [installation guide](../../docs/installation.md) for the live environment, host-key checks and transfer of a reviewed commit. Prepare both disks and the bind mounts as described below. Register and publish the host configuration first; `git archive` does not include uncommitted or untracked files.

## Prepare the disks

The installation uses separate eMMC and SSD devices. Identify both against the declared configuration before running Disko.

On the live system, inspect `lsblk -o NAME,SIZE,MODEL,SERIAL,TRAN,FSTYPE,UUID,MOUNTPOINTS`, `ls -l /dev/disk/by-id/` and `findmnt`. Match the eMMC and SSD paths in the two files to the physical devices and verify that neither is the installer or an active filesystem. Stop if the identity or existing contents are uncertain.

From the reviewed Nixfleet checkout on the live system, generate dry-run scripts for both modes using the complete host configuration. Inspect both printed scripts and confirm that they target exactly the intended eMMC and SSD before running either for real:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy --dry-run --flake "path:$PWD#wy-lsv6"
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode format,mount --dry-run --flake "path:$PWD#wy-lsv6"
```

**For a fresh installation only:** after verifying both scripts and accepting data destruction, run `destroy` once for both disks. It also recursively unmounts filesystems under `/mnt`.

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy --flake "path:$PWD#wy-lsv6"
```

Only after `destroy` succeeds, format and mount both disks:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode format,mount --flake "path:$PWD#wy-lsv6"
```

## Mount the installation targets

Disko's `format,mount` operation mounts the eMMC and SSD in dependency order. The SSD mount hook creates the four source directories and mounts them at `/mnt/nix`, `/mnt/var`, `/mnt/home` and `/mnt/data`. The installation root must already be mounted when the hook runs. If a target is already mounted, the hook accepts it only when it is the expected directory; otherwise it stops. If the disks were already initialized in an earlier attempt, skip `destroy` and `format`; use `--mode mount` with the same flake if mounting is needed. Before mounting the eMMC at `/mnt`, unmount any SSD filesystem already mounted below `/mnt` so it is not hidden by the root mount.

Verify that `/mnt`, `/mnt/boot` and `/mnt/.162024800101` are mounted from the expected partitions, and that all four bind mounts are present:

```sh
findmnt -R /mnt
```

Confirm that `/mnt/nix`, `/mnt/var`, `/mnt/home` and `/mnt/data` are bind mounts from the expected SSD directories before running `sudo nixos-install --flake "path:$PWD#wy-lsv6"`. If the live environment restarts, use the same flake with `--mode mount`; the hook recreates the bind mounts. Do not repeat formatting.

After installation, follow [commissioning](../../docs/installation.md#commission-the-host). Manual Comin confirmation and disabled automatic reboots remain in effect until the installed system and both disks have been verified.
