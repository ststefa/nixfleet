{ lib, ... }:

{
  nixfleet.common.firewall.rules.http = {
    allowedTCPPorts = lib.mkDefault [ 80 443 ];
    log = lib.mkDefault true;
  };

  networking.firewall = {
    logRefusedConnections = lib.mkDefault true;
    logReversePathDrops = lib.mkDefault true;
  };
}
