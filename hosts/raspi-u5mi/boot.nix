{
  imports = [
    ../../modules/boot/raspberry.nix
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.configurationLimit = 20;
}
