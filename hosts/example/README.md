# Migrate an installed NixOS host

Use this template to bring an existing installation under fleet management without repartitioning it. For a blank machine, start with [installation from USB](../../docs/installation.md). Only machines registered in [hosts/default.nix](../default.nix) participate in deployment.

## Preserve access and boot settings

Migrating an existing machine should preserve its installed boot and access settings. Record and back up those details before adapting the template.

Back up `/etc/nixos` on the target and keep a recovery console available. Record the installed `system.stateVersion`, bootloader, filesystems, network and administrator access. Preserve these during enrollment. Treat bootloader and disk migrations as separate changes. If retaining GRUB, explicitly disable the profile’s systemd-boot default and preserve the installed GRUB settings.

From the development checkout, create a new host directory and retrieve the installed hardware configuration. Replace `my-host` with the actual hostname and use the existing SSH account.

```sh
cp -R hosts/example hosts/my-host
scp my-host:/etc/nixos/hardware-configuration.nix hosts/my-host/hardware-configuration.nix
```

Carry over separate mount definitions, bootloader settings and required local services. If the machine already uses Disko, retain its existing disk modules and imports. Choose [boot](../../docs/storage.md#boot-profiles) and [network](../../docs/network.md) profiles independently. Review the [site defaults](../../site/README.md), especially SSH keys, sudo and firewall access.

## Register and publish

The fleet needs a host definition and a published revision before the existing machine can be tested against the new configuration.

Set the architecture and a regular administrator account in the copied `hosts/my-host/host.nix`.

```nix
{
  system = "x86_64-linux";
  mainUser = "admin";
}
```

Add `"my-host"` to the explicit list in [hosts/default.nix](../default.nix). The directory and list entry define the hostname; copying a directory without registering it does not add a host.

Choose the NixOS release with `release`. Omit it to use the flake default. For example, the [Raspberry Pi hosts](../../docs/storage.md#keeping-a-compatible-nixos-release-on-raspberry-pi) use `system = "aarch64-linux";` and `release = "25.05";` to retain a compatible release. The release selects matching Nixpkgs and Home Manager inputs; add another pair in `flake.nix` when a different release is needed. Keep the installed `system.stateVersion` when changing releases.

Keep credentials outside Git and provision any required [secrets](../../docs/secrets.md) separately.

For a controlled handover, ensure these overrides appear once inside the module in the copied [configuration.nix](configuration.nix). The fresh installation example already includes them.

```nix
nixfleet.services.comin.deployConfirmer.mode = "manual";
nixfleet.services.comin.reboot.enable = false;
```

Review the [administrator keys](../../site/common/users.nix) and [Git remote](../../site/services/comin.nix). Run the following in a checkout with no unrelated staged changes. Check the staged diff for secrets, unrelated files and missing imports before committing.

```sh
just eval
git add hosts/default.nix hosts/my-host
git diff --cached
```

If you added a release input, stage the corresponding `flake.nix` and `flake.lock` changes as well.

Once reviewed, commit and publish the configuration. The push makes the revision available to all existing hosts.

```sh
git commit -m "Register my-host"
git push origin HEAD:main && git rev-parse HEAD
```

For a new installation, [return to the live system procedure](../../docs/installation.md#4-transfer-the-published-revision). The remaining steps apply only to an existing installation.

## Test the migration

Test the published configuration on the existing host before handing deployment over to Comin. This makes it possible to verify access and service behavior first.

Transfer the published commit to a fresh directory on the running host.

```sh
git archive HEAD | ssh my-host 'mkdir ~/nixfleet-bootstrap && tar -x -C ~/nixfleet-bootstrap'
```

On the target, activate temporarily. This changes the running system while preserving the previous boot default.

```sh
cd ~/nixfleet-bootstrap
sudo nixos-rebuild test --flake "path:$PWD#my-host"
systemctl --failed
```

Verify DNS, storage, required services, sudo and a second SSH login. If the test fails, keep the previous boot default and repair the configuration before proceeding. Once the test succeeds, make it persistent from the same directory.

```sh
sudo nixos-rebuild switch --flake "path:$PWD#my-host"
```

Continue with [commissioning](../../docs/installation.md#commission-the-host). Keep the original backup until a successful managed deployment and reboot. The managed `/etc/nixos/README` points to the repository used for subsequent changes.
