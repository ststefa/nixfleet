{ lib, ... }:

{
  # All fleet hosts use UEFI, including the Raspberry Pis with UEFI firmware.
  boot.loader = {
    systemd-boot.enable = lib.mkDefault true;
    systemd-boot.configurationLimit = lib.mkDefault 10;
    # Firmware-specific exceptions stay in the host configuration.
    efi.canTouchEfiVariables = lib.mkDefault true;
  };
}
