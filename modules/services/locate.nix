{ lib, ... }:

{
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "services" "locate" "enable" ]
      [ "services" "locate" "enable" ])
  ];

  nixfleet.services.locate.enable = lib.mkDefault true;
}
