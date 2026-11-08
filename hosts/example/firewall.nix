{
  # nftables is the fleet default, independently of the network profile.
  # nixfleet.common.firewall.nftables.enable = false;
  # nixfleet.common.firewall.enable = false;

  # Replace the common port sets; service-owned openings still merge normally.
  # nixfleet.common.firewall.allowedTCPPorts = [ 22 443 ];
  # nixfleet.common.firewall.allowedUDPPorts = [ 51820 ];

  # Native additions merge with common ports and service-owned openings.
  # networking.firewall.allowedTCPPorts = [ 8080 ];
  # networking.firewall.allowedUDPPorts = [ 5353 ];
  # For example, preserve an existing k3s/flannel policy independently of profile:
  # networking.firewall.allowedTCPPorts = [ 6443 ];
  # networking.firewall.allowedUDPPorts = [ 8472 ];
}
