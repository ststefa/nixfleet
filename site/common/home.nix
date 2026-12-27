{ mainUser, ... }:

{
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";
  home-manager.users.${mainUser} = {
    imports = [ ./git.nix ];
    home.stateVersion = "25.05";
  };
}
