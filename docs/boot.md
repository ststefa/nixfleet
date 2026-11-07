# Shared UEFI boot configuration

<!-- TOC -->

- [Profiles and host overrides](#profiles-and-host-overrides)
- [One-time Q1RS migration](#one-time-q1rs-migration)
- [Validation](#validation)

<!-- /TOC -->

Both boot profiles import `modules/boot/common.nix`. This shared module sets native NixOS defaults with `lib.mkDefault`: `boot.loader.systemd-boot.enable = true` and `boot.loader.systemd-boot.configurationLimit = 10`. Each host imports its own `boot.nix`, which explicitly imports a profile under `modules/boot/` and its local `hardware-configuration.nix`. No architecture dispatch, additional framework or new `nixfleet.*` options are needed. Boot profiles and network profiles are selected independently. Hardware scans and filesystem definitions remain in their existing files.

| Host | Bootloader | Generation limit | EFI variable writes | Explicit timeout |
| --- | --- | --- | --- | --- |
| `wy-q1rs` | systemd-boot, replacing GRUB | 10 | Enabled | Native default |
| `wy-elo2` | systemd-boot, unchanged | 10 | Enabled | Native default |
| `raspi-u5mi` | systemd-boot, unchanged | 20 | Disabled | 2 seconds |
| `raspi-5zhd` | systemd-boot, unchanged | 10 | Disabled | 2 seconds |

The Pis already boot through UEFI firmware, so they use the same NixOS bootloader interface as the x86_64 hosts. This does not apply to arbitrary Raspberry Pi installations without UEFI firmware. The existing Pi kernel packages, initrd modules, command-line parameters, filesystem UUIDs, firmware arrangement, Nixpkgs pin and state versions are retained.

## Profiles and host overrides

```text
modules/boot/common.nix       # Shared systemd-boot defaults
modules/boot/standard.nix     # Standard UEFI firmware policy
modules/boot/raspberry.nix    # Existing pinned Pi UEFI/ACPI configuration
hosts/<hostname>/boot.nix    # Profile import and host-specific exceptions
```

`standard.nix` defaults EFI variable writes to `true`. Both Wyse hosts select it. `raspberry.nix` defaults EFI variable writes to `false`, the loader timeout to two seconds and `boot.kernelPackages` to `pkgs.linuxPackages_rpi4`. Both Pis select it. Scalar defaults can be overridden normally through native `boot.*` options.

The Raspberry profile adds `cgroup_enable=cpuset`, `cgroup_memory=1` and `cgroup_enable=memory` using `lib.mkBefore`, preserving their order before host-specific arguments. It also adds the existing `xhci_pci`, `xhci_hcd`, `uas`, `usb_storage` and `sd_mod` initrd modules. These lists are additive so hardware-scan modules and host additions are retained. Deliberately replacing an entire list requires the usual `lib.mkForce` mechanism and also affects native contributions.

Profile and hardware imports stay together and in that order to preserve the existing merged initrd module list. The host files keep their exceptions: U5MI sets the generation limit to 20; 5ZHD adds `rootdelay=10` and `usb-storage.quirks=152d:0578:u`; Q1RS retains its serial kernel parameters and custom serial getty. Elo2 only imports the standard profile. The [example boot file](../hosts/example/boot.nix) contains profile-selection and override examples.

For example, a Pi host entry point for boot is:

```nix
{
  imports = [
    ../../modules/boot/raspberry.nix
    ./hardware-configuration.nix
  ];
  boot.loader.systemd-boot.configurationLimit = 20;
}
```

The Raspberry profile encodes the existing setup on the pinned 25.05 input. It does not install or discover firmware and is not a generic Raspberry Pi installer. Do not change the Nixpkgs pin, state version, firmware or storage layout just to select a profile.

## One-time Q1RS migration

The repository now selects systemd-boot for Q1RS. This does not install it on the running machine. The pinned NixOS systemd-boot installer normally updates an existing installation and explicitly fails if none is found. Switching from GRUB therefore requires a one-time `nixos-rebuild switch --install-bootloader`; a normal comin deployment alone is insufficient.

Suspend comin and check that no deployment is still running before this maintenance step. Following the [local maintenance procedure](deployment.md#local-emergency-changes-without-git), export the reviewed commit from comin's bare Git repository into a separate source directory. Verify that its root contains `flake.nix` and that the printed commit ID is the intended bootloader change. A plain directory copy of `/var/lib/comin/repository` is not a working checkout. From the exported source directory on Q1RS, run:

```sh
sudo nixos-rebuild switch --install-bootloader --flake .#wy-q1rs
sudo bootctl status
sudo efibootmgr -v
```

This writes bootloader files to the existing EFI system partition and can update UEFI boot entries and their order. It does not repartition the SSD or run Disko. Inspect the resulting systemd-boot installation and firmware entries before rebooting. Keep recovery media available for the first boot. After verifying boot, serial login and SSH, reconcile the configuration with Git and resume comin as described in the maintenance procedure. Subsequent comin deployments use the normal systemd-boot update path. Old GRUB firmware entries or files may remain; do not assume they were removed or constitute a maintained fallback.

Q1RS keeps `console=tty0`, `console=ttyS0,115200n8` and its custom serial getty. Those configure kernel output and login, not the bootloader menu. GRUB's own serial driver is removed. The systemd-boot menu uses the UEFI console; serial access to that menu depends on firmware console redirection and has not been verified on this host. A successful serial login after boot does not prove that an older generation can be selected over serial at the boot menu.

## Validation

```sh
just eval
just config wy-q1rs boot.loader
just config raspi-u5mi boot.loader
```

Evaluation checks configuration and system derivation construction. It cannot prove firmware behavior, installation success or serial boot-menu access. No remote activation or reboot is performed by this repository change.
