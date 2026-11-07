{ ... }:

{
  fileSystems."/.storage" = {
    device = "/dev/disk/by-uuid/0d371ee3-4c9c-4e7b-ac92-172194d93045";
    fsType = "ext4";
    neededForBoot = true;
  };

  fileSystems."/nix" = {
    device = "/.storage/nix";
    fsType = "none";
    options = [ "bind" ];
    depends = [ "/.storage" ];
    neededForBoot = true;
  };

  fileSystems."/var" = {
    device = "/.storage/var";
    fsType = "none";
    options = [ "bind" ];
    depends = [ "/.storage" ];
    neededForBoot = true;
  };

  fileSystems."/home" = {
    device = "/.storage/home";
    fsType = "none";
    options = [ "bind" ];
    depends = [ "/.storage" ];
  };

  fileSystems."/data" = {
    device = "/.storage/data";
    fsType = "none";
    options = [ "bind" ];
    depends = [ "/.storage" ];
  };
}
