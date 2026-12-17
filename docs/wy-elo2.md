# Boot-critical storage on wy-elo2

`wy-elo2` boots from eMMC but needs its SSD for `/nix` and `/var`. The same SSD supplies `/home` and `/data` through bind mounts. Keep the disk available during recovery. See the [mount definitions](../hosts/wy-elo2/filesystems.nix) for the actual UUID and paths.

## Rename the existing base mount without formatting

A mount rename preserves the filesystem and its contents. **Do not format the SSD or switch these mounts on a running system.**

1. Verify the disk identity and existing mounts. Keep a working boot generation and console access available. Check `sudo comin status`, wait for any active deployment and stop `comin.service` before publishing the change.
2. Update the base path and dependent mounts together. Run `just eval`, commit and transfer the reviewed snapshot. Verify the paths in the transferred source. A package diff cannot confirm mount changes.
3. From that source on Elo2, run `sudo nixos-rebuild boot --flake "path:$PWD#wy-elo2"`. Verify the new boot entry and unchanged live mounts. Publish the same commit while Comin is stopped.
4. Reboot and check the SSD, all four bind mounts, existing data and `sudo comin status`. If boot fails, select the previous generation and reconcile Git before allowing another deployment.
