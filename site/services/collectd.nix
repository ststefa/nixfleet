{ lib, ... }:

{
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
}
