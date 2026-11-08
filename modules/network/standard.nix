{ lib, ... }:

{
  imports = [ ./common.nix ];

  nixfleet.common.network.useDHCP = lib.mkDefault false;

  systemd.network.networks.enp1s0 = {
    matchConfig.Name = lib.mkDefault "enp1s0";
    networkConfig = {
      DHCP = lib.mkDefault "ipv4";
      IPv6AcceptRA = lib.mkDefault true;
    };
  };
}
