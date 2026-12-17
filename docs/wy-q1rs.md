# Optional storage on wy-q1rs

`wy-q1rs` runs the [central logging service](opensearch.md). The [system disk](../hosts/wy-q1rs/disk-config.nix) holds the EFI partition and root filesystem. Serial login is available after boot. Verify firmware console redirection separately before relying on serial access to the [boot menu](boot.md).

## External data SSD

The [external SSD](../hosts/wy-q1rs/data-disk.nix) provides `/data` for OpenSearch and Vector. The host can boot without it. Verify `findmnt /data` before troubleshooting logging services or writing data.

For a replacement disk, follow the [additional-disk procedure](additional-disks.md). **Never run destructive initialization against the full Q1RS flake.** It also includes the internal system disk. Verify the replacement's identity and restore the data from backup.
