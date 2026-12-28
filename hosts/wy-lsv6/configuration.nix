{ inputs, lib, pkgs, unstable, mainUser, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./boot.nix
    ./hardware-configuration.nix
    ./network.nix
    ./disk-config.nix
    ./data-disk.nix
  ];

  # Keep the OS on stable while using the existing newer Atuin pin.
  nixfleet.services.atuin.package = unstable.atuin;

  # Select the installation's initial state version, then keep it on upgrades.
  system.stateVersion = "26.05";
}
