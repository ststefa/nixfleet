{ lib, options, ... }:

{
  # Retain the NixOS prompt, but omit its extra newline before each prompt.
  programs.bash.promptInit = lib.mkDefault (lib.replaceStrings
    [ "PS1=\"\\n" ]
    [ "PS1=\"" ]
    options.programs.bash.promptInit.default);

  programs.bash.interactiveShellInit = ''
    HISTSIZE=100000
    HISTFILESIZE=200000
    HISTCONTROL=ignoreboth
    shopt -s histappend
  '';

  # Keep native aliases such as ls, ll and l; add independent fleet defaults.
  nixfleet.common.shell.shellAliases = lib.mapAttrs (_: lib.mkDefault) {
    # A usability hack that makes aliases work in a sudo context
    # This would not usually be possible as sudo will not evaluate the alias
    sudo = "sudo ";
    # ls
    la = "ll -a";
    # systemd
    syc = "systemctl";
    joc = "journalctl";
    nec = "networkctl";
    "rec" = "resolvectl";
  };
}
