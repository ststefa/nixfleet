{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "console" name ]
      [ "console" name ]
  ) [ "font" "keyMap" "useXkbConfig" ];

  nixfleet.common.console = {
    font = lib.mkDefault "Lat2-Terminus16";
    keyMap = lib.mkDefault "de";
    useXkbConfig = lib.mkDefault false;
  };
}
