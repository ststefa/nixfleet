{ lib, ... }:

{
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "timeZone" ]
      [ "time" "timeZone" ])
  ];

  nixfleet.common.timeZone = lib.mkDefault "Europe/Berlin";
}
