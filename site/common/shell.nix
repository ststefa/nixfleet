{ lib, ... }:

{
  programs.bash.interactiveShellInit = ''
    HISTSIZE=100000
    HISTFILESIZE=200000
    HISTCONTROL=ignoreboth
    shopt -s histappend
  '';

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
