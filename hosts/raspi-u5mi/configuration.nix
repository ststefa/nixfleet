# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ ... }:

{
  imports =
    [ # Boot imports the profile and the hardware scan.
      ./boot.nix
      ./network.nix
      ./firewall.nix
    ];
# Failing experiment with nonworking firmware in 26.05+mainline kernel; add pkgs to the module arguments to enable it.
#hardware.firmware = [
#  (pkgs.runCommand "rpi5-acpi-wifi-firmware" { } ''
#    mkdir -p "$out/lib/firmware/brcm"
#
#    cp \
#      "${pkgs.raspberrypiWirelessFirmware}/lib/firmware/brcm/brcmfmac43455-sdio.txt" \
#      "$out/lib/firmware/brcm/brcmfmac43455-sdio.Raspberry Pi Foundation-Raspberry Pi 5 Model B.txt"
#  '')
#];

  #nixpkgs.config.allowUnfreePredicate = pkg: true;

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # Pi specific stuff
  # https://git.christophhollizeck.dev/Daholli/nixos-config/pulls/10/files#diff-17a95fc4674a4945f5611622072f48d68eb24433
  #raspberry-pi-nix.board = "bcm2712";
  # Generates config.txt
  #hardware = {
  #  raspberry-pi = {
  #    config = {
  #      all = {
  #        base-dt-params = {
  #          BOOT_UART = {
  #            value = 1;
  #            enable = true;
  #          };
  #          uart_2ndstage = {
  #            value = 1;
  #            enable = true;
  #          };
  #        };
  #        dt-overlays = {
  #          disable-bt = {
  #            enable = true;
  #            params = { };
  #          };
  #        };
  #      };
  #    };
  #  };
  #};

  nixfleet.roles.opensearch.client.enable = true;

  system.stateVersion = "25.05";

}
