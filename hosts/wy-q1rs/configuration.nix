{ config, lib, pkgs, unstable, ... }:

{
  imports = [
    ./hardware-configuration.nix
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

  networking.hostName = "wy-q1rs";
  networking.domain = "heldenzeit.net";

  networking.useDHCP = false;
  networking.dhcpcd.enable = false;

  networking.nftables.enable = true;

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
        22
        80
        443
      ];
  };

  systemd.network = {
    enable = true;
    networks.enp1s0 = {
      matchConfig.Name = "enp1s0";
      networkConfig = {
        DHCP = "ipv4";
        IPv6AcceptRA = true;
        # The LAN view of nom.cx fails local DNSSEC validation with missing-key.
        DNSSECNegativeTrustAnchors = [ "nom.cx" ];
      };
    };
  };

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
    settings.X11Forwarding = true;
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

  services.locate = {
    enable = true;
  };

  services.resolved = {
    enable = true;
    settings.Resolve.DNSSEC = "allow-downgrade";
  };

  # Keep the OS on stable while using the existing newer Atuin pin.
  nixfleet.services.atuin.package = unstable.atuin;

  system.stateVersion = "26.05";

  # Deployments will be managed by comin using the locked flake inputs.
  system.autoUpgrade = {
    enable = false;
    allowReboot = false;
  };

  # Optional overrides for the shared garbage collection defaults:
  # nixfleet.common.nix.gc = {
  #   automatic = false;
  #   dates = "05:30";
  #   persistent = false;
  #   options = "--delete-older-than 30d";
  # };

  # comin manages system-generation retention.
}
