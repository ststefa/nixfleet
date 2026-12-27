{ ... }:

let
  diskSerial = "1772602008000301";
  storageMount = "/.${diskSerial}";
in
{
  # Base-mount changes affect /nix and /var; use the boot-only migration in docs/storage.md#boot-critical-storage-on-wy-elo2.
  fileSystems."${storageMount}" = {
    device = "/dev/disk/by-uuid/0d371ee3-4c9c-4e7b-ac92-172194d93045";
    fsType = "ext4";
    neededForBoot = true;
  };

  fileSystems."/nix" = {
    device = "${storageMount}/nix";
    fsType = "none";
    options = [ "bind" ];
    depends = [ storageMount ];
    neededForBoot = true;
  };

  fileSystems."/var" = {
    device = "${storageMount}/var";
    fsType = "none";
    options = [ "bind" ];
    depends = [ storageMount ];
    neededForBoot = true;
  };

  fileSystems."/home" = {
    device = "${storageMount}/home";
    fsType = "none";
    options = [ "bind" ];
    depends = [ storageMount ];
  };

  fileSystems."/data" = {
    device = "${storageMount}/data";
    fsType = "none";
    options = [ "bind" ];
    depends = [ storageMount ];
  };
}
