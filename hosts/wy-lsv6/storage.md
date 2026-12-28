# wy-lsv6 storage and initial installation

The eMMC provides `/` and `/boot`; the internal SSD provides `/nix`, `/var`, `/home` and `/data`. The SSD is mounted at `/.162024800101`, with bind mounts for those four directories. The base mount, `/nix` and `/var` are required for boot. Without the SSD the host cannot boot normally.

The [eMMC definition](disk-config.nix) and [SSD definition](data-disk.nix) are separate so each standalone Disko operation targets only one device. The device paths are intended identifiers, not proof of the attached disks. Verify both on the actual machine before proceeding. Initialization destroys their current contents.

Use the [installation guide](../../docs/installation.md) for the live environment, host-key checks and transfer of a reviewed commit. Unlike that guide's single-disk example, prepare both disks and the bind mounts as described below. Register and publish the host configuration first; `git archive` does not include uncommitted or untracked files.

## Prepare the disks

On the live system, inspect `lsblk -o NAME,SIZE,MODEL,SERIAL,TRAN,FSTYPE,UUID,MOUNTPOINTS`, `ls -l /dev/disk/by-id/` and `findmnt`. Match the eMMC and SSD paths in the two files to the physical devices and verify that neither is the installer or an active filesystem. Stop if the identity or existing contents are uncertain.

From the reviewed Nixfleet checkout on the live system, generate a dry-run script for each disk. Inspect both printed scripts and confirm that each targets only its intended disk before running either for real:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --dry-run ./hosts/wy-lsv6/disk-config.nix

sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --dry-run ./hosts/wy-lsv6/data-disk.nix
```

After verifying both scripts and accepting data destruction, run the same commands without `--dry-run`: **eMMC first**, then SSD. The eMMC is mounted at `/mnt` and `/mnt/boot`. The SSD is mounted at `/mnt/.162024800101`; its Disko post-mount hook creates the four source directories.

## Mount the installation targets

Before installing, verify that `/mnt`, `/mnt/boot` and `/mnt/.162024800101` are mounted from the expected partitions. The standalone SSD Disko operation creates the source directories but does not apply the NixOS bind-mount declarations. Set up those mounts on the live system:

```sh
sudo mkdir -p /mnt/nix /mnt/var /mnt/home /mnt/data
for directory in nix var home data; do
  sudo mount --bind "/mnt/.162024800101/$directory" "/mnt/$directory"
done
findmnt -R /mnt
```

Confirm that `/mnt/nix`, `/mnt/var`, `/mnt/home` and `/mnt/data` are bind mounts from the expected SSD directories before running `sudo nixos-install --flake "path:$PWD#wy-lsv6"`. If the live environment restarts, use the same individual Disko files with `--mode mount` and recreate the bind mounts; do not repeat formatting.

After installation, follow [commissioning](../../docs/installation.md#commission-the-host). Manual Comin confirmation and disabled automatic reboots remain in effect until the installed system and both disks have been verified.
