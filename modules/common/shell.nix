{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "common" "shell" name ]
      [ "environment" name ]
  ) [ "shellAliases" "shellInit" "interactiveShellInit" "loginShellInit" ];

  # Keep native aliases such as ls, ll and l; add independent fleet defaults.
  nixfleet.common.shell.shellAliases = lib.mapAttrs (_: lib.mkDefault) {
    # ls
    la = "ll -A";
    # systemd
    syc = "systemctl";
    joc = "journalctl";
    nec = "networkctl";
    "rec" = "resolvectl";
  };
}
