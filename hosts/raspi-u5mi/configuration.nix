# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ./network.nix
      ./firewall.nix
      ../../modules/common/packages.nix
    ];
# Failing experiment with nonworking firmware in 26.05+mainline kernel
#hardware.firmware = [
#  (pkgs.runCommand "rpi5-acpi-wifi-firmware" { } ''
#    mkdir -p "$out/lib/firmware/brcm"
#
#    cp \
#      "${pkgs.raspberrypiWirelessFirmware}/lib/firmware/brcm/brcmfmac43455-sdio.txt" \
#      "$out/lib/firmware/brcm/brcmfmac43455-sdio.Raspberry Pi Foundation-Raspberry Pi 5 Model B.txt"
#  '')
#];

  boot = {
    # https://nixos.wiki/wiki/NixOS_on_ARM/Raspberry_Pi_5
    kernelPackages = pkgs.linuxPackages_rpi4;
    # Use mainline kernel
    #kernelPackages = pkgs.linuxPackages;
    # https://github.com/NixOS/nixpkgs/blob/master/pkgs/applications/networking/cluster/k3s/docs/CLUSTER_UPKEEP.md#raspberry-pi-not-working
    kernelParams = [ "cgroup_enable=cpuset" "cgroup_memory=1" "cgroup_enable=memory" ];
    loader = {
      # Preserve the working Raspberry Pi UEFI setup without NVRAM writes.
      efi.canTouchEfiVariables = false;
      systemd-boot.configurationLimit = 20;
      timeout = 2;
    };
    initrd.availableKernelModules = [
      "xhci_pci"
      "xhci_hcd"
      "uas"
      "usb_storage"
      "sd_mod"
    ];
  };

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

  system.stateVersion = "25.05";

}
