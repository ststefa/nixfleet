# wy-elo2 storage

The existing 238.5 GiB Intenso SSD has ATA serial `1772602008000301` and device identifier `/dev/disk/by-id/ata-INTENSO_SSD_1772602008000301`. Its ext4 partition is selected by the unchanged UUID `0d371ee3-4c9c-4e7b-ac92-172194d93045`. The OS root and EFI partition remain on eMMC.

`hosts/wy-elo2/filesystems.nix` mounts the existing SSD at `/.1772602008000301`. The existing `nix/`, `var/`, `home/` and `data/` directories remain bind-mounted at `/nix`, `/var`, `/home` and `/data`. The SSD base, `/nix` and `/var` retain `neededForBoot = true`. This SSD is required for boot; the optional-disk `nofail` policy used for an additional data-only disk does not apply here.

## Rename the existing base mount without formatting

The change from `/.storage` to `/.1772602008000301` only changes mount paths and their dependencies. It does not change the partition table, filesystem UUID, directories or file contents. No data copy, directory rename on the SSD, Disko invocation or formatting is needed. Keep the existing native filesystem configuration; this migration does not convert Elo2 to Disko.

Because `/nix` and `/var` are involved, do not deploy this rename through a live `switch`. Stage a boot generation and reboot so the initrd mounts the SSD and its boot-critical bind mounts at the new paths from the start.

### 1. Verify the existing system and stop automatic deployment

Before pushing the rename commit, on Elo2:

```sh
sudo comin status
findmnt /.storage
findmnt /nix
findmnt /var
readlink -f /run/current-system
```

Confirm that no build activation or deployment is in progress. Record the current system path for recovery, then stop the agent so publishing the commit cannot trigger a live switch:

```sh
sudo systemctl stop comin.service
```

This is a temporary operational stop, not a permanent configuration change. The service remains enabled for the next boot. Other hosts can continue deploying normally.

### 2. Transfer the reviewed commit

Run `just eval` on the development machine and review the diff. Commit the rename locally, then transfer that exact committed snapshot:

```sh
git archive HEAD | ssh wy-elo2 'mkdir -p ~/nixfleet-mount-rename && tar -x -C ~/nixfleet-mount-rename'
```

The snapshot includes committed files only. Confirm Elo2's agent is stopped before pushing that same commit to the deployment branch. Publishing it before reboot also ensures that comin will see the intended configuration when it starts again.

If `git status --short` still lists `hosts/wy-elo2/filesystems.nix` as modified on the development machine, commit that change before archiving. Otherwise the archive contains the previous mount configuration. An empty package diff also occurs for a mount-only change, so inspect the configured mount itself before staging the boot.

### 3. Prepare the next boot without changing live mounts

On Elo2, validate the transferred configuration first. The assertions require the serial-based base mount and reject the old base mount:

```sh
cd ~/nixfleet-mount-rename
nix --extra-experimental-features 'nix-command flakes' eval \
  --raw --no-update-lock-file \
  "path:$PWD#nixosConfigurations.wy-elo2.config.fileSystems" \
  --apply 'fs: assert builtins.hasAttr "/.1772602008000301" fs; assert !(builtins.hasAttr "/.storage" fs); fs."/.1772602008000301".device'
```

The expected result is `/dev/disk/by-uuid/0d371ee3-4c9c-4e7b-ac92-172194d93045`. If evaluation fails, transfer the commit containing the mount rename and repeat this check. Once it succeeds, stage the boot generation:

```sh
cd ~/nixfleet-mount-rename
sudo nixos-rebuild boot --flake "path:$PWD#wy-elo2"
readlink -f /run/current-system
readlink -f /nix/var/nix/profiles/system
findmnt /.storage
```

`boot` builds the candidate, updates the normal system profile and installs its boot entry without switching the running system. The running system and `/.storage` mount should still be the old ones at this point. If the build or boot-entry installation fails, resolve that failure before rebooting; do not attempt to repair it by formatting the SSD.

After the command succeeds and the reviewed commit has been pushed:

```sh
sudo reboot
```

### 4. Verify after reboot

```sh
findmnt /.1772602008000301
findmnt /nix
findmnt /var
findmnt /home
findmnt /data
findmnt /.storage
systemctl --failed
sudo comin status
```

The new base mount must use the original ext4 filesystem. `/nix`, `/var`, `/home` and `/data` must still refer to their original directories on that SSD. There should be no mount at `/.storage`; an empty leftover mountpoint directory on the eMMC is harmless. Verify access to existing data. Comin should be running again and converge on the published commit. Starting it explicitly with `sudo systemctl start comin.service` is appropriate if it is inactive and no activation is running.

If the new boot fails, select the previous NixOS generation in the boot menu. Its initrd still uses `/.storage` and the same filesystem UUID, so the unchanged disk layout supports that rollback. Keep the previous generation until the migration has been verified. Reconcile the Git configuration before allowing comin to redeploy after a rollback.
