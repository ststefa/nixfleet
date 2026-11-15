{
  nixfleet.common.firewall.rules = {
    kubernetes_api.allowedTCPPorts = [ 6443 ];
    flannel.allowedUDPPorts = [ 8472 ];
  };
}
