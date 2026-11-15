{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "sudo" name ]
      [ "security" "sudo" name ]
  ) [ "enable" "wheelNeedsPassword" "extraConfig" ];
}
