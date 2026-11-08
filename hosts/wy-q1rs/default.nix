{ inputs, pkgs, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./configuration.nix
  ];

  # Just for testing
  nixfleet.common.packages.exclude = [ pkgs.age ];
}
