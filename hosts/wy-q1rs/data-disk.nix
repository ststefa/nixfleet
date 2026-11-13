{ config ? null, rootMountPoint ? "/mnt", ... }:
let
  diskSerial = "2025041501525";
  storageMount = "/.${diskSerial}";
  # NixOS supplies config; the standalone Disko CLI supplies rootMountPoint.
  mountRoot = if config == null then rootMountPoint else config.disko.rootMountPoint;
in
{
  # Keep this file usable on its own: formatting it must never include the OS disk.
  disko.devices.disk."data-${diskSerial}" = {
    type = "disk";
    device = "/dev/disk/by-id/ata-SSD_256GB_${diskSerial}";
    content = {
      type = "gpt";
      partitions.data = {
        size = "100%";
        type = "8300";
        content = {
          type = "filesystem";
          format = "ext4";
          mountpoint = storageMount;
          mountOptions = [ "nofail" "x-systemd.device-timeout=10s" ];
          postMountHook = ''
            mkdir -p "${mountRoot}${storageMount}/data"
          '';
        };
      };
    };
  };

  fileSystems."/data" = {
    device = "${storageMount}/data";
    fsType = "none";
    options = [ "bind" "nofail" ];
    depends = [ storageMount ];
  };
}
