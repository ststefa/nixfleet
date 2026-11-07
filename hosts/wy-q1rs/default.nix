{ inputs, pkgs, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./configuration.nix
  ];

  nixfleet.services.comin.deployConfirmer.mode = "without";

  # Replace the mode assignment above to require manual confirmation:
  # nixfleet.services.comin.deployConfirmer.mode = "manual";
  # Or replace it with delayed automatic confirmation:
  # nixfleet.services.comin.deployConfirmer = {
  #   mode = "auto";
  #   autoconfirm_duration = 60;
  # };

  # Disable automatic reboots.
  # nixfleet.services.comin.reboot.enable = false;

  # Reboot if required at 04:00 daily in the host's timezone.
  # nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";

  # Just for testing
  nixfleet.common.packages.exclude = [ pkgs.age ];
  # Replace the exclusion list above to exclude more packages or none:
  # nixfleet.common.packages.exclude = [ pkgs.age pkgs.vim ];
  # nixfleet.common.packages.exclude = [ ];

  # mkHost's hostname, mainUser and Nixpkgs input are configured in flake.nix.
  # The shared user definition also accepts native, host-specific additions:
  # users.users.rsq1.description = "Q1RS administrator";
}
