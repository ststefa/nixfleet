{
  imports = [ ../../modules/network/standard.nix ];

  # Optional network overrides; interface settings use native NixOS options.
  # nixfleet.common.network.domain = "example.net";
  # systemd.network.networks.enp1s0.networkConfig.DHCP = "no";
  # systemd.network.networks.enp1s0.address = [ "192.168.11.31/24" ];
  # systemd.network.networks.enp1s0.networkConfig.Gateway = "192.168.11.1";
  # systemd.network.networks.enp1s0.networkConfig.DNS = [ "192.168.11.21" ];
}
