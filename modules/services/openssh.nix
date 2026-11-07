{ lib, ... }:

{
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "openssh" name ]
      [ "services" "openssh" name ]
  ) [ "enable" "settings" ];

  nixfleet.services.openssh = {
    enable = lib.mkDefault true;
    settings = {
      X11Forwarding = lib.mkDefault true;
      PermitRootLogin = lib.mkDefault "prohibit-password";
    };
  };
}
