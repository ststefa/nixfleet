{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "timeZone" ]
      [ "time" "timeZone" ])
  ];

  nixfleet.common.timeZone = lib.mkDefault "Europe/Berlin";
}
