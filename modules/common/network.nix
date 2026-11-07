{ lib, hostname, ... }:

{
  imports = map (path:
    lib.mkAliasOptionModule
      ([ "nixfleet" "common" "network" ] ++ path)
      ([ "networking" ] ++ path)
  ) [ [ "domain" ] [ "useDHCP" ] [ "useNetworkd" ] [ "dhcpcd" "enable" ] ];

  nixfleet.common.network = {
    domain = lib.mkDefault "heldenzeit.net";
    dhcpcd.enable = lib.mkDefault false;
  };

  networking.hostName = hostname;

  # Profiles supply interface configuration; no interface names belong here.
  systemd.network.enable = lib.mkDefault true;
}
