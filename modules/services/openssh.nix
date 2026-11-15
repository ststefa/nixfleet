{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "openssh" name ]
      [ "services" "openssh" name ]
  ) [ "enable" "settings" ];
}
