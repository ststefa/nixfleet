{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "nix" "gc" name ]
      [ "nix" "gc" name ]
  ) [ "automatic" "dates" "persistent" "options" ];

  # Keep this additive so hosts can enable further experimental features.
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  nixfleet.common.nix.gc = {
    automatic = lib.mkDefault true;
    dates = lib.mkDefault "04:00";
    # Catch up timer runs missed while the machine was powered off.
    persistent = lib.mkDefault true;
    options = lib.mkDefault "--delete-older-than 7d";
  };
}
