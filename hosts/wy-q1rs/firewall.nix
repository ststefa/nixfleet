{
  nixfleet.common.firewall.nftables.enable = true;

  # Optional overrides for the common firewall policy.
  # nixfleet.common.firewall.enable = false;
  # nixfleet.common.firewall.allowedTCPPorts = [ 22 443 ];
  # nixfleet.common.firewall.allowedUDPPorts = [ 51820 ];
  # Native additions merge with fleet ports and service-managed openings.
  # networking.firewall.allowedTCPPorts = [ 8080 ];
}
