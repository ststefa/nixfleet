{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "sudo" name ]
      [ "security" "sudo" name ]
  ) [ "enable" "wheelNeedsPassword" "extraConfig" ];

  nixfleet.common.sudo = {
    enable = lib.mkDefault true;
    # Should really be true, but you can't beat convenience
    wheelNeedsPassword = lib.mkDefault false;
    # Keep this additive: other NixOS modules also contribute sudoers lines.
    extraConfig = lib.mkBefore ''
      # Keep auth for this many minutes
      Defaults timestamp_timeout=60
      '';
  };
}
