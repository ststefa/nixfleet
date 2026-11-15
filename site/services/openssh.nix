{ lib, ... }:

{
  nixfleet.services.openssh = {
    enable = lib.mkDefault true;
    settings = {
      X11Forwarding = lib.mkDefault true;
      PermitRootLogin = lib.mkDefault "prohibit-password";
    };
  };
}
