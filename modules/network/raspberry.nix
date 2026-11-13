{ lib, ... }:

{
  imports = [ ./common.nix ];

  nixfleet.common.network.useNetworkd = lib.mkDefault true;

  systemd.network.networks.end0 = {
    matchConfig.Name = lib.mkDefault "end0";
    networkConfig = {
      DHCP = lib.mkDefault "ipv4";
      IPv6AcceptRA = lib.mkDefault true;
    };
    # Preserve the workaround for SSH hangs observed with MTU 1500.
    linkConfig.MTUBytes = lib.mkDefault 1400;
  };

  # Keep the working wpa_supplicant setup; wlan0 networkd policy stays local.
  networking.wireless = {
    enable = lib.mkDefault true;
    secretsFile = lib.mkDefault "/etc/wireless-secrets.conf";
    networks."Huuskontor".pskRaw = lib.mkDefault "ext:psk";
  };

  nixfleet.services.secrets = {
    secrets.huuskontor = {
      path = lib.mkDefault "kv/data/nixfleet/shared/huuskontor";
      destination = lib.mkDefault "/etc/wireless-secrets.conf";
      template = lib.mkDefault "psk={{ .psk }}\n";
    };
  };
}
