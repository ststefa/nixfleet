{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "timeZone" ]
      [ "time" "timeZone" ])
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "i18n" "defaultLocale" ]
      [ "i18n" "defaultLocale" ])
  ] ++ map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "console" name ]
      [ "console" name ]
  ) [ "font" "keyMap" "useXkbConfig" ];
}
