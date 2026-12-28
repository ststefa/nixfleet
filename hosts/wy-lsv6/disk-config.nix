{
  disko.devices.disk.mmc = {
    type = "disk";
    # The eMMC holds the system root and EFI partition; see storage.md.
    device = "/dev/disk/by-id/mmc-hB8aP__0x102d9011";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
