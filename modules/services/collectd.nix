{ config, lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [ ../common/firewall-rules.nix ] ++ map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "collectd" name ]
      [ "services" "collectd" name ]
  ) [ "enable" "buildMinimalPackage" "extraConfig" "plugins" ];

  # Apply ordering at the native target: a lines alias consumes mkAfter while
  # merging its own definitions before forwarding them to the target option.
  # These lines must follow the native module's short Hostname setting.
  services.collectd.extraConfig = lib.mkAfter ''
    Interval 30
    Hostname "${config.networking.hostName}${lib.optionalString (config.networking.domain != null) ".${config.networking.domain}"}"
    '';

  # Requires pulls the target in; After orders startup behind it.
  systemd.services.collectd = lib.mkIf config.services.collectd.enable {
    requires = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };

  nixfleet.common.firewall.rules.collectd.allowedTCPPorts = lib.mkIf config.services.collectd.enable [ 9103 ];
}
