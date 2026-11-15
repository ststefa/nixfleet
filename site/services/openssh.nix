{ lib, ... }:

{
  nixfleet.services.openssh = {
    enable = lib.mkDefault true;
    logFirewallConnections = lib.mkDefault true;
    settings = {
      X11Forwarding = lib.mkDefault true;
      PermitRootLogin = lib.mkDefault "prohibit-password";
    };
  };
}
