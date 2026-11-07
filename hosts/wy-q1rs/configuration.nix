{ config, lib, pkgs, unstable, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/common/packages.nix
    ./disk-config.nix
  ];

  boot = {
    loader = {
      grub = {
        enable = true;
        efiSupport = true;
        device = "nodev";
        configurationLimit = 10;

        extraConfig = ''
          serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
          terminal_input console serial
          terminal_output console serial
        '';
      };

      efi.canTouchEfiVariables = true;
    };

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

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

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

  nix.gc = {
    automatic = true;
    persistent = true;
    dates = "04:00";
  };

  # comin manages system-generation retention.
}
