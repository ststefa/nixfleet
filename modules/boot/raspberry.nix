{ lib, pkgs, ... }:

{
  imports = [ ./common.nix ];

  boot = {
    # Preserve the working UEFI/ACPI setup on the pinned Raspberry Pi release.
    kernelPackages = lib.mkDefault pkgs.linuxPackages_rpi4;
    loader = {
      efi.canTouchEfiVariables = lib.mkDefault false;
      timeout = lib.mkDefault 2;
    };

    # Keep these before host-specific arguments such as rootdelay and quirks.
    kernelParams = lib.mkBefore [
      "cgroup_enable=cpuset"
      "cgroup_memory=1"
      "cgroup_enable=memory"
    ];

    # Add to the generated hardware scan; do not replace its module list.
    initrd.availableKernelModules = [
      "xhci_pci"
      "xhci_hcd"
      "uas"
      "usb_storage"
      "sd_mod"
    ];
  };
}
