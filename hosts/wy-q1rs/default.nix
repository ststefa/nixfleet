{ inputs, pkgs, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./configuration.nix
  ];

  nixfleet.services.comin.deployConfirmer.mode = "without";

  # Just for testing
  nixfleet.common.packages.exclude = [ pkgs.age ];
}
