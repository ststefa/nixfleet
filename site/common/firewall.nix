{ lib, ... }:

{
  nixfleet.common.firewall.allowedTCPPorts = lib.mkDefault [ 22 80 443 ];
}
