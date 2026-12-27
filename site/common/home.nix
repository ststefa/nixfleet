{ mainUser, ... }:

{
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";
  home-manager.users.${mainUser} = { lib, osConfig, ... }: {
    imports = [ ./git.nix ];
    home.stateVersion = "25.05";

    # Remove only the obsolete, dangling default link after enabling XDG paths.
    home.activation.removeDanglingNixProfile = lib.mkIf (osConfig.nix.settings.use-xdg-base-directories or false) (lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      profile="$HOME/.nix-profile"
      if [ -L "$profile" ] && [ ! -e "$profile" ] && \
        [ "$(readlink "$profile")" = "$HOME/.local/state/nix/profiles/profile" ]; then
        run rm -- "$profile"
      fi
    '');
  };
}
