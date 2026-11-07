{ config, lib, pkgs, unstable, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./network.nix
    ./firewall.nix
    ../../modules/common/packages.nix
    ./disk-config.nix
  ];

  boot = {
    # The systemd-boot menu uses the firmware console, not GRUB's serial driver.
    # Keep local display and serial kernel output; the last console is primary.
    kernelParams = [
      "console=tty0"
      "console=ttyS0,115200n8"
    ];
  };

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
  ];

  systemd.services."serial-getty@ttyS0" = {
    enable = true;
    serviceConfig.ExecStart = [
      ""
      "@${pkgs.util-linux}/sbin/agetty agetty -o '-p -- \\u' -L 115200 - vt220"
    ];
  };

  # Keep the OS on stable while using the existing newer Atuin pin.
  nixfleet.services.atuin.package = unstable.atuin;

  system.stateVersion = "26.05";

  # comin manages system-generation retention.
}
