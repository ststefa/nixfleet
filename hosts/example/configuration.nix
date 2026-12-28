{ lib, pkgs, unstable, mainUser, ... }:

{
  imports = [
    ./boot.nix
    ./hardware-configuration.nix
    ./network.nix
    ./firewall.nix
  ];

  # Select the installation's initial state version, then keep it on upgrades.
  system.stateVersion = "26.05";

  # For initial installation or migration, uncomment both settings below.
  # Review and approve deployments manually and keep automatic reboots disabled
  # until the host is verified; then adopt the site's normal policy by
  # deleting this block.
  #nixfleet.services.comin.deployConfirmer.mode = "manual";
  #nixfleet.services.comin.reboot.enable = false;

  # Other approval modes for normal operation:
  # nixfleet.services.comin.deployConfirmer = {
  #   mode = "auto";
  #   autoconfirm_duration = 60;
  # };
  # nixfleet.services.comin.deployConfirmer.mode = "without";

  # Schedule the automatic reboot eligibility check instead of the default immediate check.
  # nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
  # A null schedule selects the default immediate check.
  # nixfleet.services.comin.reboot.at = null;

  # Locale, console and sudo defaults can be changed individually.
  # nixfleet.common.timeZone = "UTC";
  # nixfleet.common.i18n.defaultLocale = "de_DE.UTF-8";
  # nixfleet.common.console.font = "Lat2-Terminus16";
  # nixfleet.common.console.keyMap = "us";
  # nixfleet.common.console.useXkbConfig = false;
  # nixfleet.common.sudo.enable = true;
  # nixfleet.common.sudo.wheelNeedsPassword = true;
  # nixfleet.common.sudo.extraConfig = "Defaults passwd_timeout=5";

  # Host aliases merge with common and service-provided aliases.
  # nixfleet.common.shell.shellAliases = {
  #   host-status = "systemctl --failed";
  #   la = "ls -lah";
  #   collectd-logs = "sudo journalctl -u collectd.service -n 100 --no-pager";
  #   "..." = null;
  # };
  # Use portable sh syntax in the common initialization hooks.
  # nixfleet.common.shell.interactiveShellInit = ''
  #   mkcd() {
  #     mkdir -p -- "$1" && cd -- "$1"
  #   }
  # '';
  # nixfleet.common.shell.loginShellInit = "umask 027";

  # Host packages are added to the shared site and service packages.
  # environment.systemPackages = [ pkgs.hello ];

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

  # Persistent OpenBao KV-v2 files; the default template writes the value field.
  # Provision the host's AppRole identity separately; see docs/secrets.md.
  # nixfleet.services.secrets = {
  #   enable = true;
  #   secrets.api-token = {
  #     path = "kv/data/nixfleet/shared/api-token";
  #     destination = "/var/lib/myservice/token";
  #     template = "{{ .value }}";
  #   };
  # };

  # NixOS 26.05 resolver overrides; domain exceptions belong in network.nix.
  # nixfleet.services.resolved.settings.Resolve.DNSSEC = "no";
  # nixfleet.services.resolved.settings.Resolve.DNSOverTLS = "opportunistic";
  # On the pinned NixOS 25.05 Pis use the older native API instead:
  # nixfleet.services.resolved.dnssec = "false";

  # Atuin defaults and nested settings can be overridden individually.
  # nixfleet.services.atuin.package = unstable.atuin;
  # Or select the host's stable package instead:
  # nixfleet.services.atuin.package = pkgs.atuin;
  # nixfleet.services.atuin.enable = false;
  # nixfleet.services.atuin.enableBashIntegration = false;
  # nixfleet.services.atuin.flags = [ ];
  # nixfleet.services.atuin.settings.filter_mode = "session";
  # nixfleet.services.atuin.settings.sync_address = "https://atuin.example.org";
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
