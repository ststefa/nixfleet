# Hardware settings retained from the verified SSD installation.
# This file is maintained manually; Disko provides the filesystem definitions.
{ lib, ... }:

{
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  boot.initrd.availableKernelModules = [
    "ahci"
    "xhci_pci"
    "usb_storage"
    "sd_mod"
  ];
}
