{ config ? null, rootMountPoint ? "/mnt", ... }:

let
  diskSerial = "162024800101";
  storageMount = "/.${diskSerial}";
  # NixOS supplies config; the standalone Disko CLI supplies rootMountPoint.
  mountRoot = if config == null then rootMountPoint else config.disko.rootMountPoint;
in
{
  # Keep the SSD separate from the eMMC in standalone Disko operations; see storage.md.
  disko.devices.disk."data-${diskSerial}" = {
    type = "disk";
    device = "/dev/disk/by-id/ata-SanDisk_SD8SN8U512G1122_${diskSerial}";
    content = {
      type = "gpt";
      partitions.data = {
        size = "100%";
        type = "8300";
        content = {
          type = "filesystem";
          format = "ext4";
          mountpoint = storageMount;
          postMountHook = ''
            mkdir -p "${mountRoot}${storageMount}/nix" "${mountRoot}${storageMount}/var" \
              "${mountRoot}${storageMount}/home" "${mountRoot}${storageMount}/data"
          '';
        };
      };
    };
  };

  # The system needs the SSD for /nix and /var during boot.
  fileSystems."${storageMount}".neededForBoot = true;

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
