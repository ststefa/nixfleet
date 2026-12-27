{ lib, options, ... }:

{
  # Git reads ~/.gitconfig after the XDG configuration, so replace both.
  home.file.".gitconfig" = {
    text = "";
    force = true;
  };
  xdg.configFile."git/config".force = true;

  programs.git = {
    enable = true;
    lfs.enable = true;
    ignores = [ "*~" ".DS_Store" ];

    # Home Manager 25.05 uses extraConfig; newer releases call it settings.
    ${if lib.hasAttrByPath [ "programs" "git" "settings" ] options then "settings" else "extraConfig"} = {
      # Set user.name and user.email here or in a host-specific Home Manager module.
      init.defaultBranch = "main";
      push.autoSetupRemote = true;
      pull.rebase = "merges";
      pull.ff = "only";
      alias = {
        alias = "!git config --get-regexp ^alias\\.";
        brh = "branch";
        cht = "checkout";
        cle = "clone";
        cot = "commit";
        dif = "diff";
        feh = "fetch";
        mee = "merge";
        puh = "push";
        pul = "pull";
        ree = "rebase";
        ret = "reset";
        sth = "stash";
        sts = "status";
      };
    };
  };
}
