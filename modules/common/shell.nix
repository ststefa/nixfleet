{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "shell" name ]
      [ "environment" name ]
  ) [ "shellAliases" "shellInit" "interactiveShellInit" "loginShellInit" ];
}
