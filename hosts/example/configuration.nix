{ lib, pkgs, unstable, mainUser, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./network.nix
    ./firewall.nix
    ../../modules/common/packages.nix
  ];

  # Select the installation's initial state version, then keep it on upgrades.
  system.stateVersion = "26.05";

  # Native boot options override the shared systemd-boot defaults.
  # boot.loader.systemd-boot.configurationLimit = 20;
  # boot.loader.timeout = 10;
  # boot.loader.efi.canTouchEfiVariables = false;
  # Serial kernel output does not enable a serial bootloader menu.
  # boot.kernelParams = [ "console=tty0" "console=ttyS0,115200n8" ];

  # Locale, console and sudo defaults can be changed individually.
  # nixfleet.common.timeZone = "UTC";
  # nixfleet.common.i18n.defaultLocale = "de_DE.UTF-8";
  # nixfleet.common.console.font = "Lat2-Terminus16";
  # nixfleet.common.console.keyMap = "us";
  # nixfleet.common.console.useXkbConfig = false;
  # nixfleet.common.sudo.enable = true;
  # nixfleet.common.sudo.wheelNeedsPassword = true;
  # nixfleet.common.sudo.extraConfig = "Defaults passwd_timeout=5";

  # Add packages normally; exclude only from the shared fleet package set.
  # environment.systemPackages = [ pkgs.hello ];
  # nixfleet.common.packages.exclude = [ pkgs.age pkgs.vim ];
  # Or keep the complete common set:
  # nixfleet.common.packages.exclude = [ ];
  # Replace a common package with another pinned version:
  # nixfleet.common.packages.exclude = [ pkgs.git ];
  # environment.systemPackages = [ unstable.git ];

  # Additional Nix features merge with the shared nix-command/flakes list.
  # nix.settings.experimental-features = [ "ca-derivations" ];

  # Override the shared GC policy; each field is independent.
  # nixfleet.common.nix.gc = {
  #   automatic = false;
  #   dates = "05:30";
  #   persistent = false;
  #   options = "--delete-older-than 30d";
  # };

  # The shared primary user is selected through mainUser in flake.nix.
  # Add host-specific metadata or groups through native user options.
  # users.users.${mainUser}.description = "Example host administrator";
  # users.users.${mainUser}.extraGroups = [ "systemd-journal" ];
  # users.users.${mainUser}.openssh.authorizedKeys.keys = [ "ssh-ed25519 REPLACE_WITH_PUBLIC_KEY" ];

  # OpenSSH settings retain upstream names and validation.
  # nixfleet.services.openssh.enable = false;
  # nixfleet.services.openssh.settings.X11Forwarding = false;
  # nixfleet.services.openssh.settings.PermitRootLogin = "no";
  # Other native options are available without an alias.
  # services.openssh.ports = [ 2222 ];
  # nixfleet.services.locate.enable = false;
  # nixfleet.services.resolved.enable = false;

  # NixOS 26.05 resolver overrides; nom.cx is exempted globally by default.
  # nixfleet.services.resolved.settings.Resolve.DNSSEC = "no";
  # nixfleet.services.resolved.settings.Resolve.DNSOverTLS = "opportunistic";
  # Add another domain while retaining the nom.cx exception:
  # nixfleet.services.resolved.settings.Resolve.DNSSECNegativeTrustAnchors = [ "nom.cx" "example.net" ];
  # On the pinned NixOS 25.05 Pis use the older native API instead:
  # nixfleet.services.resolved.dnssec = "false";
  # nixfleet.services.resolved.extraConfig = "DNSSECNegativeTrustAnchors=nom.cx example.net";

  # Atuin defaults and nested settings can be overridden individually.
  # nixfleet.services.atuin.package = unstable.atuin;
  # Or select the host's stable package instead:
  # nixfleet.services.atuin.package = pkgs.atuin;
  # nixfleet.services.atuin.enable = false;
  # nixfleet.services.atuin.enableBashIntegration = false;
  # nixfleet.services.atuin.flags = [ ];
  # nixfleet.services.atuin.settings.filter_mode = "session";
  # nixfleet.services.atuin.settings.sync_address = "https://atuin.example.net";
  # nixfleet.services.atuin.settings.daemon.sync_frequency = 120;

  # Collectd plugin definitions override individual shared plugin defaults.
  # nixfleet.services.collectd.enable = false;
  # nixfleet.services.collectd.buildMinimalPackage = false;
  # nixfleet.services.collectd.plugins.cpu = "ReportByCpu true";
  # nixfleet.services.collectd.plugins.uptime = "";
  # nixfleet.services.collectd.extraConfig = "# Additional collectd directives";
  # Use the native path for text that must follow generated configuration.
  # services.collectd.extraConfig = lib.mkOrder 2000 "Interval 60";
}
