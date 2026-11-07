{
  # Preserve existing k3s/flannel openings independently of network profiles.
  networking.firewall.allowedTCPPorts = [ 6443 ];
  networking.firewall.allowedUDPPorts = [ 8472 ];
}
