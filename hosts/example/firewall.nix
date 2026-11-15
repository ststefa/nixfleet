{ lib, ... }:
{
  # Override the site's default HTTP allowance.
  # nixfleet.common.firewall.rules.http.allowedTCPPorts = [ 443 ];
  # nixfleet.common.firewall.rules.http.log = false;

  # Add a host-specific incoming port allowance with a stable rule name.
  # nixfleet.common.firewall.rules.my_application = {
  #   allowedTCPPorts = [ 12345 ];
  #   allowedUDPPorts = [ 12345 ];
  #   allowedTCPPortRanges = [{ from = 12000; to = 12010; }];
  #   interfaces = [ "enp1s0" ];
  #   log = true;
  # };

  # Disable a named rule or replace an ordinary additive contribution.
  # nixfleet.common.firewall.rules.my_application.enable = false;
  # nixfleet.common.firewall.rules.collectd.allowedTCPPorts = lib.mkForce [ 19103 ];
  # Also update the Collectd plugin configuration when changing its port.

  # Common lists use the common_tcp/common_udp rule names.
  # nixfleet.common.firewall.allowedTCPPorts = [ 8080 ];
  # nixfleet.common.firewall.allowedUDPPorts = [ 5353 ];

  # Native firewall controls remain available.
  # nixfleet.common.firewall.nftables.enable = false;
  # nixfleet.common.firewall.enable = false;
}
