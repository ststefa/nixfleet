{ lib, pkgs, ... }:

{
  imports = [
    ../../modules/boot/standard.nix
    ./hardware-configuration.nix
    # For the existing Pi UEFI/ACPI setup, replace the profile import above:
    # ../../modules/boot/raspberry.nix
  ];

  # Boot and network profiles are selected independently.
  # boot.loader.systemd-boot.configurationLimit = 20;
  # boot.loader.timeout = 10;
  # boot.loader.efi.canTouchEfiVariables = false;

  # Kernel and initrd module lists are additive; replace only deliberately.
  # boot.kernelParams = [ "rootdelay=10" ];
  # boot.initrd.availableKernelModules = [ "nvme" ];
  # boot.kernelPackages = pkgs.linuxPackages;
  # boot.kernelParams = lib.mkForce [ "console=tty0" ];

  # Serial kernel output does not enable a serial bootloader menu.
  # boot.kernelParams = [ "console=tty0" "console=ttyS0,115200n8" ];
  # services.getty.serialSpeeds = [ 115200 ];
}
