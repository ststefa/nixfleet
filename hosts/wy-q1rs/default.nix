{ pkgs, ... }:

{
  imports = [
    ./configuration.nix
    ../../modules/services/comin.nix
  ];

  services.comin.deployConfirmer.mode = "without";

  nixfleet.packages.exclude = [ pkgs.age ];
}
