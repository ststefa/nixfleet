{ lib, ... }:

{
  nixfleet.common.sudo = {
    enable = lib.mkDefault true;
    wheelNeedsPassword = lib.mkDefault false;
    # Keep this additive: other NixOS modules also contribute sudoers lines.
    extraConfig = lib.mkBefore ''
      # Keep auth for this many minutes
      Defaults timestamp_timeout=60
      '';
  };
}
