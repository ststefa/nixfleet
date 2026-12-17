# Boot profiles

Choose a boot profile based on the firmware, kernel and console requirements. Both supplied profiles use systemd-boot with UEFI. The [standard profile](../modules/boot/standard.nix) enables serial login. The [Raspberry profile](../modules/boot/raspberry.nix) selects a board-specific kernel and leaves EFI variables untouched. Keep disk layout and device quirks with the host.

## Changing a bootloader

Preserve the installed loader when [enrolling a host](../hosts/example/README.md). A move from GRUB to systemd-boot needs a separate maintenance window. A routine Comin switch assumes the loader is already installed.

Before migrating, verify UEFI mode, the mounted EFI partition and recovery access. [Pause Comin](deployment.md#local-emergency-changes-without-git) and use a reviewed source checkout. The initial `nixos-rebuild switch --install-bootloader` can change both EFI files and firmware boot order.

Inspect `bootctl status` and `efibootmgr -v` before rebooting. Verify boot, console login and SSH before resuming automation. A working serial login does not guarantee access to the firmware boot menu.

For examples of different boot requirements, compare [a system with a boot-critical SSD](wy-elo2.md) and [one with an optional data SSD](wy-q1rs.md).
