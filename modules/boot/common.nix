{ lib, ... }:

{
  # All fleet hosts use UEFI, including the Raspberry Pis with UEFI firmware.
  # The importing profile supplies its firmware policy.
  boot.loader = {
    systemd-boot.enable = lib.mkDefault true;
    systemd-boot.configurationLimit = lib.mkDefault 10;
  };
}
