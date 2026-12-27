{ lib, ... }:

{
  nix.settings.use-xdg-base-directories = lib.mkDefault true;

  nixfleet.common.nix.gc = {
    automatic = lib.mkDefault true;
    dates = lib.mkDefault "04:00";
    # Catch up timer runs missed while the machine was powered off.
    persistent = lib.mkDefault true;
    options = lib.mkDefault "--delete-older-than 7d";
  };
}
