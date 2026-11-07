{ config, lib, pkgs, unstable, ... }:

let
  cfg = config.nixfleet.services.atuin;
  # Use the host's pinned Nixpkgs release, not system.stateVersion.
  native = lib.versionAtLeast lib.trivial.release "26.05";
  toml = pkgs.formats.toml { };

  settings = lib.recursiveUpdate {
    update_check = false;
    sync_address = "http://blubox.heldenzeit.net:8888";
    auto_sync = true;
    filter_mode = "host";
    style = "compact";
    enter_accept = true;
    show_help = false;
    show_tabs = false;
    prefers_reduced_motion = true;
    keys = {
      scroll_exits = false;
      exit_past_line_start = false;
      accept_past_line_end = false;
    };
    sync.records = true;
    daemon.enabled = true;
    search.filters = [ "global" "session" "host" ];
    ui.columns = [
      "duration"
      { type = "time"; width = 7; }
      { type = "host"; width = 9; }
      "command"
    ];
  } (if native then {
    sync_frequency = "1m";
    search_mode = "daemon-fuzzy";
    search = {
      frequency_score_multiplier = 1.0;
      recency_score_multiplier = 2.0;
      frecency_score_multiplier = 1.0;
    };
    daemon = {
      autostart = false;
      systemd_socket = true;
      sync_frequency = 60;
    };
  } else {
    sync_frequency = "0";
    daemon = {
      autostart = true;
      sync_frequency = 30;
    };
  });
in
{
  # NixOS 25.05 has no programs.atuin option to alias. Keep the same field names
  # across both backends and preserve its existing TOML, hook and package choices.
  options.nixfleet.services.atuin = {
    enable = lib.mkEnableOption "the fleet Atuin configuration" // { default = true; };
    package = lib.mkOption {
      type = lib.types.package;
      default = if native then pkgs.atuin else unstable.atuin;
      description = "Atuin package installed in the system profile.";
    };
    enableBashIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the Atuin Bash integration.";
    };
    flags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "--disable-up-arrow" ];
      description = "Flags passed to the Atuin shell integration.";
    };
    settings = lib.mkOption {
      type = toml.type;
      default = { };
      description = "Atuin settings written to /etc/atuin/config.toml.";
    };
  };

  config = lib.mkMerge [
    {
      nixfleet.services.atuin.settings = lib.mapAttrsRecursive (_: lib.mkDefault) settings;
    }

    (lib.mkIf cfg.enable {
      environment.sessionVariables.ATUIN_CONFIG_DIR = "/etc/atuin";
    })

    # Only define native options when the host's NixOS release provides them.
    (lib.optionalAttrs native {
      programs.atuin = {
        inherit (cfg) enable package enableBashIntegration flags settings;
      };
    })

    (lib.optionalAttrs (!native) (lib.mkIf cfg.enable {
      environment.systemPackages = [ cfg.package ];
      environment.etc."atuin/config.toml".source = toml.generate "atuin-config" cfg.settings;
      programs.bash.interactiveShellInit = lib.mkIf cfg.enableBashIntegration ''
        eval "$(${pkgs.atuin}/bin/atuin init bash ${lib.escapeShellArgs cfg.flags})"
      '';
    }))
  ];
}
