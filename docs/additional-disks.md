# Adding additional disks

This procedure adds an additional data disk to an existing NixOS host managed by nixfleet. The disk can be internal or external; the configuration uses persistent device identifiers rather than relying on its connection type. Disko describes and initializes the disk; NixOS maintains its mounts after deployment. Initializing the disk is a separate, explicit operation. A comin deployment does not partition or format it.

## 1. Identify the disk and decide what it will hold

On the target, inspect devices and current mounts:

```sh
lsblk -o NAME,SIZE,MODEL,SERIAL,TRAN,FSTYPE,UUID,MOUNTPOINTS
ls -l /dev/disk/by-id/
findmnt /data
```

Match size, model and the full `by-id` symlink to the intended device. The displayed `SERIAL` column can be truncated; inspect the complete symlink before copying its serial into the configuration. Use a persistent `by-id` device path, never `/dev/sdb`. An enclosure's USB serial can differ from the drive's ATA serial. Retain one consistent identity and verify it again before initialization.

Confirm whether existing filesystems on that physical disk may be erased. Separately inspect any existing `/data` contents; mounting a new filesystem there hides those files rather than moving them. This procedure does not migrate existing host data or move `/nix`, `/var` or `/home`.

## 2. Write an isolated Disko file

Use [the Q1RS data-disk file](../hosts/wy-q1rs/data-disk.nix) as a template. Adapt its `diskSerial`, full device path, disk attribute name and intended bind mount for the new disk. The serial determines the hidden base mount, `/.<serial>`. GPT partition labels include the unique Disko disk name, allowing several additional disks without label collisions.

The template creates one ext4 partition occupying the available disk, mounts it at `/.<serial>`, creates its `data/` directory through Disko's post-mount hook and bind-mounts that directory at `/data`. The hook handles both the NixOS installation root and the standalone CLI's `--root-mountpoint`. Additional disks need their own isolated files and distinct public mountpoints; two disks cannot both supply `/data` at once.

Import the file in the host configuration. Keep the destructive initialization file limited to that one additional disk, separate from the host's existing root and boot disk. The standalone Disko CLI consumes its `disko.devices` declaration; its native `fileSystems` bind mount becomes active through the NixOS module import.

The template uses `nofail` for the base and bind mounts and a ten-second device timeout, so a missing additional disk does not make the OS depend on it for boot. Storage-dependent services should declare `RequiresMountsFor=/data` through `systemd.services.<name>.unitConfig.RequiresMountsFor = "/data";` so they do not write into an unmounted local directory.

## 3. Validate and transfer the reviewed configuration

On the development machine:

```sh
just eval
git diff
```

Commit the reviewed files locally, including the isolated disk file, but **do not push the deployment commit** yet. Transfer that committed snapshot to the target using its SSH alias:

```sh
git archive HEAD | ssh '<hostname>' 'mkdir -p ~/nixfleet-storage && tar -x -C ~/nixfleet-storage'
```

The archive includes committed files only. On the target, enter `~/nixfleet-storage`. The commands below resolve Disko from that snapshot's locked input using `--inputs-from`, so the initialization tool matches the configuration.

## 4. Inspect the isolated initialization plan

The following command only builds the script and prints its path. It does not execute the script. Replace `<hostname>` and the filename with the reviewed configuration:

```sh
ssh <hostname>
cd ~/nixfleet-storage
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --root-mountpoint / --dry-run \
  ./hosts/<hostname>/data-disk.nix
```

Inspect the printed script and confirm that its disk list contains only the intended additional device. Check its actual `by-id` target with `readlink -f` and `lsblk` immediately before executing it. Do not use `--flake .#<hostname>` for this operation: the full host configuration also includes its OS disk.

## 5. Initialize only the additional disk

Repeat the above command without the `--dry-run` argument. It destroys the old partition table and filesystems of the disk declared in the isolated file. Run it only after the device and erasure scope are confirmed:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --root-mountpoint / \
  "./hosts/<hostname>/data-disk.nix"
```

`--root-mountpoint /` mounts the additional filesystem at its live base mount instead of under `/mnt`; the hook then creates `data/` on that filesystem. At this stage Disko has not activated the native `/data` bind mount. `format,mount` is also a mutating operation, not a harmless validation mode. Never initialize an already populated data disk during a routine deployment.

## 6. Deploy and verify

Push the reviewed commit from the development machine and let comin deploy it. On the target, inspect:

```sh
sudo comin status
findmnt /data
systemctl --failed
```

Also inspect `findmnt '/.<serial>'`, substituting the configured serial. Confirm ext4 on the correct additional partition, `/data` bound from that filesystem's `data/` directory, and unchanged OS and home mounts. Routine future deployments reuse the existing filesystem; they do not recreate it. Keep or remove the temporary `~/nixfleet-storage` snapshot as appropriate after verification.

The [Q1RS instructions](wy-q1rs.md#external-data-ssd) show the exact identity and commands for that host.

## Renaming an existing base mount

An existing disk can adopt the serial-based mount naming without recreating its filesystem. Change the base mount and all bind sources and dependencies together, retaining the filesystem UUID and existing directories. Do not follow the initialization steps above for an existing populated disk. If boot-critical paths such as `/nix` or `/var` use the disk, stage the change with `nixos-rebuild boot` and reboot instead of performing a live switch. The [Elo2 migration](wy-elo2.md#rename-the-existing-base-mount-without-formatting) documents the coordinated comin stop, boot-only deployment and verification.
