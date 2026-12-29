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
          # These Disko hooks prepare bind mounts under the installation root;
          # the installed system uses the fileSystems declarations below.
          preMountHook = ''
            if [ "${mountRoot}" = "/" ] || ! mountpoint -q "${mountRoot}"; then
              echo "Mount the installation root at ${mountRoot} before mounting the data disk" >&2
              exit 1
            fi
          '';
          postMountHook = ''
            for directory in nix var home data; do
              source="${mountRoot}${storageMount}/$directory"
              target="${mountRoot}/$directory"
              mkdir -p "$source" "$target"
              if mountpoint -q "$target"; then
                if ! [ "$source" -ef "$target" ]; then
                  echo "Unexpected mount at $target; refusing to replace it" >&2
                  exit 1
                fi
              else
                mount --bind "$source" "$target"
              fi
            done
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
