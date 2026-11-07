{ config, lib, pkgs, unstable, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./network.nix
    ./firewall.nix
    ../../modules/common/packages.nix
    ./disk-config.nix
  ];

  # Optional shared boot overrides; native option names are used here.
  # boot.loader.systemd-boot.configurationLimit = 20;
  # boot.loader.timeout = 10;
  # boot.loader.efi.canTouchEfiVariables = false;

  # Optional shared locale, console and sudo overrides.
  # nixfleet.common.timeZone = "UTC";
  # nixfleet.common.i18n.defaultLocale = "de_DE.UTF-8";
  # nixfleet.common.console.font = "Lat2-Terminus16";
  # nixfleet.common.console.keyMap = "us";
  # nixfleet.common.console.useXkbConfig = false;
  # nixfleet.common.sudo.enable = true;
  # nixfleet.common.sudo.wheelNeedsPassword = true;
  # nixfleet.common.sudo.extraConfig = "Defaults passwd_timeout=5";

  # Additional packages merge with the common set.
  # environment.systemPackages = [ pkgs.hello ];
  # Package exclusions are configured in this host's default.nix.

  # Additional Nix features merge with the shared nix-command/flakes list.
  # nix.settings.experimental-features = [ "ca-derivations" ];

  boot = {
    # The systemd-boot menu uses the firmware console, not GRUB's serial driver.
    # Keep local display and serial kernel output; the last console is primary.
    kernelParams = [
      "console=tty0"
      "console=ttyS0,115200n8"
    ];
  };

  # Optional service overrides; uncomment individual settings as needed.
  # nixfleet.services.openssh.enable = false;
  # nixfleet.services.openssh.settings.X11Forwarding = false;
  # nixfleet.services.openssh.settings.PermitRootLogin = "no";
  # nixfleet.services.locate.enable = false;
  # nixfleet.services.resolved.enable = false;
  # nixfleet.services.resolved.settings.Resolve.DNSSEC = "no";

  # Optional collectd overrides; plugin fields override individual defaults.
  # nixfleet.services.collectd.enable = false;
  # nixfleet.services.collectd.buildMinimalPackage = false;
  # nixfleet.services.collectd.plugins.cpu = "ReportByCpu true";
  # nixfleet.services.collectd.plugins.uptime = "";
  # nixfleet.services.collectd.extraConfig = "# Additional collectd directives";
  # Order-sensitive overrides must follow the native generated configuration.
  # services.collectd.extraConfig = lib.mkOrder 2000 "Interval 60";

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

  # Optional Atuin overrides; replace the package assignment above to use stable.
  # nixfleet.services.atuin.package = pkgs.atuin;
  # nixfleet.services.atuin.enable = false;
  # nixfleet.services.atuin.enableBashIntegration = false;
  # nixfleet.services.atuin.flags = [ ];
  # nixfleet.services.atuin.settings.filter_mode = "session";
  # nixfleet.services.atuin.settings.daemon.sync_frequency = 120;

  system.stateVersion = "26.05";

  # Optional overrides for the shared garbage collection defaults:
  # nixfleet.common.nix.gc = {
  #   automatic = false;
  #   dates = "05:30";
  #   persistent = false;
  #   options = "--delete-older-than 30d";
  # };

  # comin manages system-generation retention.
}
