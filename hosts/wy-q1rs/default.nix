{
  imports = [
    ./configuration.nix
    ../../modules/services/comin.nix
  ];

  services.comin.deployConfirmer.mode = "without";
}
