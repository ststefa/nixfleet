{ config, lib, options, ... }:

{
  imports = [ ../common/firewall-rules.nix ] ++ map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "caddy" name ]
      [ "services" "caddy" name ]
  ) [ "enable" "virtualHosts" ];

  config = lib.mkIf config.services.caddy.enable ({
    nixfleet.common.firewall.rules.http.allowedTCPPorts = lib.mkAfter [ 80 443 ];
  } // lib.optionalAttrs (options.services.caddy ? openFirewall) {
    services.caddy.openFirewall = lib.mkDefault false;
  });
}
