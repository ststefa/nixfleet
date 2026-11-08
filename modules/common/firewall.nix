{ config, lib, ... }:

let
  cfg = config.nixfleet.common.firewall;
in
{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "firewall" "enable" ]
      [ "networking" "firewall" "enable" ])
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "firewall" "nftables" "enable" ]
      [ "networking" "nftables" "enable" ])
  ];

  options.nixfleet.common.firewall = {
    # Separate fleet defaults from additive native service port contributions.
    allowedTCPPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ 22 80 443 ];
      description = "Fleet TCP ports, merged with native service and host port declarations.";
    };
    allowedUDPPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      description = "Fleet UDP ports, merged with native service and host port declarations.";
    };
  };

  config = {
    nixfleet.common.firewall = {
      enable = lib.mkDefault true;
      nftables.enable = lib.mkDefault true;
    };
    networking.firewall = {
      allowedTCPPorts = cfg.allowedTCPPorts;
      allowedUDPPorts = cfg.allowedUDPPorts;
    };
  };
}
