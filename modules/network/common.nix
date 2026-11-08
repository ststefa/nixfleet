{ lib, hostname, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (path:
    lib.mkAliasOptionModule
      ([ "nixfleet" "common" "network" ] ++ path)
      ([ "networking" ] ++ path)
  ) [ [ "domain" ] [ "useDHCP" ] [ "useNetworkd" ] [ "dhcpcd" "enable" ] ];

  # Extend the native per-network submodule so defaults also cover networkd's
  # generated DHCP networks, independently of interface names or profiles.
  options.systemd.network.networks = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      config.networkConfig.DNSSECNegativeTrustAnchors = lib.mkDefault [ "nom.cx" ];
    });
  };

  config = {
    nixfleet.common.network = {
      domain = lib.mkDefault "heldenzeit.net";
      dhcpcd.enable = lib.mkDefault false;
    };

    networking.hostName = hostname;

    # Profiles supply interface configuration; no interface names belong here.
    systemd.network.enable = lib.mkDefault true;
  };
}
