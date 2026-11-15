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
}
