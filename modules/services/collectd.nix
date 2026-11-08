{ config, lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "collectd" name ]
      [ "services" "collectd" name ]
  ) [ "enable" "buildMinimalPackage" "extraConfig" "plugins" ];

  nixfleet.services.collectd = {
    enable = lib.mkDefault true;
    # Keep the existing minimal build instead of pulling all optional plugins.
    buildMinimalPackage = lib.mkDefault true;
    plugins = lib.mapAttrs (_: lib.mkDefault) {
      cpu = ''
        ReportByCpu false
        ReportByState true
        ValuesPercentage true
        ReportNumCpu true'';
      cpufreq = "";
      df = ''
        ReportByDevice true
        ReportInodes true
        ValuesAbsolute true
        ValuesPercentage true'';
      disk = "";
      interface = ''
        Interface "lo"
        Interface "sit0"
        IgnoreSelected true'';
      irq = "";
      load = "ReportRelative true";
      memory = ''
        ValuesAbsolute true
        ValuesPercentage true'';
      sensors = ''
        SensorConfigFile "/etc/sensors3.conf"'';
      write_prometheus = "Port 9103";
    };
  };

  # Apply ordering at the native target: a lines alias consumes mkAfter while
  # merging its own definitions before forwarding them to the target option.
  # These lines must follow the native module's short Hostname setting.
  services.collectd.extraConfig = lib.mkAfter ''
    Interval 30
    Hostname "${config.networking.hostName}.${config.networking.domain}"
    '';

  # Requires pulls the target in; After orders startup behind it.
  systemd.services.collectd = lib.mkIf config.services.collectd.enable {
    requires = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };

  networking.firewall.allowedTCPPorts = lib.mkIf config.services.collectd.enable [ 9103 ];
}
