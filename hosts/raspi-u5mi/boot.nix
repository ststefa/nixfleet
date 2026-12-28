{
  imports = [
    ../../modules/boot/raspberry.nix
  ];

  boot.loader.systemd-boot.configurationLimit = 20;
}
