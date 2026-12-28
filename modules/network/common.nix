{ lib, hostname, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (path:
    lib.mkAliasOptionModule
      ([ "nixfleet" "common" "network" ] ++ path)
      ([ "networking" ] ++ path)
  ) [ [ "domain" ] [ "useDHCP" ] [ "useNetworkd" ] [ "dhcpcd" "enable" ] ];

  # Accept search domains from DHCP on explicit and generated network units.
  options.systemd.network.networks = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      config = {
        dhcpV4Config.UseDomains = true;
        dhcpV6Config.UseDomains = true;
      };
    });
  };

  config = {
    nixfleet.common.network = {
      # Use networkd for DHCP instead of running a second DHCP client by default.
      dhcpcd.enable = lib.mkDefault false;
    };

    networking.hostName = hostname;

    # Profiles supply interface configuration; no interface names belong here.
    systemd.network.enable = lib.mkDefault true;
  };
}
