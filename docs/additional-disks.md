# Add a data disk

Decide whether the host needs the disk to boot or only certain services need it. For example, [wy-elo2](wy-elo2.md) needs its SSD for `/nix` and `/var`. [wy-q1rs](wy-q1rs.md#external-data-ssd) can boot without its logging volume as long as the logging services wait for the mount.

**For an existing filesystem you want to keep, skip initialization.** Declare its mounts by stable identifier. A normal NixOS rebuild applies mount configuration without repartitioning the disk.

## Prepare a new disk

1. On the host, compare `lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,UUID,MOUNTPOINTS` and `/dev/disk/by-id/` with the physical device. Check existing data on the disk and under the planned mountpoints. Back up anything needed.
2. Use the [standalone data disk](../hosts/wy-q1rs/data-disk.nix) as a template. Include only the new disk in this file and import it into the host. Require the mount for services that would otherwise write to the root filesystem.
3. Run `just eval` and commit locally. Transfer the reviewed commit to a fresh directory on the target before pushing. Run the following from that directory with the actual hostname in place of the placeholder.

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --root-mountpoint / --dry-run \
  './hosts/<hostname>/data-disk.nix'
```

## Verify before erasing

The dry run prints a script path. Inspect the script and recheck the resolved device with `readlink -f` and `lsblk`. Stop if the plan includes any other disk, an active filesystem or data you need.

**Removing `--dry-run` erases the selected disk.** Only repeat the command without that flag after confirming the isolated target. Never substitute the full host flake.

Verify the resulting mounts and filesystems with `findmnt` before publishing. After Comin deploys, confirm the expected mounts and service access again.
