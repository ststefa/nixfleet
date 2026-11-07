{ inputs, pkgs, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./configuration.nix
  ];

  nixfleet.services.comin.deployConfirmer.mode = "without";

  # Disable automatic reboots.
  # nixfleet.services.comin.reboot.enable = false;

  # Reboot if required at 04:00 daily in the host's timezone.
  # nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";

  # Just for testing
  nixfleet.common.packages.exclude = [ pkgs.age ];
}
