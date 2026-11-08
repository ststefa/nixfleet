{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "i18n" "defaultLocale" ]
      [ "i18n" "defaultLocale" ])
  ];

  nixfleet.common.i18n.defaultLocale = lib.mkDefault "en_GB.UTF-8";
}
