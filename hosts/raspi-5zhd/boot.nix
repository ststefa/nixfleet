{
  imports = [
    ../../modules/boot/raspberry.nix
    ./hardware-configuration.nix
  ];

  boot.kernelParams = [
    "rootdelay=10"
    "usb-storage.quirks=152d:0578:u" # Preserve the working USB SSD workaround.
  ];
}
