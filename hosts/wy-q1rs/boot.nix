{ pkgs, ... }:

{
  imports = [
    ../../modules/boot/standard.nix
    ./hardware-configuration.nix
  ];

  # The systemd-boot menu uses the firmware console, not GRUB's serial driver.
  # Keep local display and serial kernel output; the last console is primary.
  boot.kernelParams = [
    "console=tty0"
    "console=ttyS0,115200n8"
  ];

  systemd.services."serial-getty@ttyS0" = {
    enable = true;
    serviceConfig.ExecStart = [
      ""
      "@${pkgs.util-linux}/sbin/agetty agetty -o '-p -- \\u' -L 115200 - vt220"
    ];
  };
}
