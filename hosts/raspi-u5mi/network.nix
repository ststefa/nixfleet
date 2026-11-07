{
  imports = [ ../../modules/network/raspberry.nix ];

  systemd.network.networks.wlan0 = {
    matchConfig.Name = "wlan0";
    networkConfig = {
      DHCP = "ipv4";
      IPv6AcceptRA = true;
    };
    linkConfig.RequiredForOnline = "no";
  };
}
