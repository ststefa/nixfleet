{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.services.secrets;
  absolutePath = lib.types.strMatching "/.+";
  secretDirectory = "/var/lib/nixfleet/secrets";
  secrets = lib.mapAttrsToList (name: secret: secret // {
    file = "${secretDirectory}/${name}";
  }) cfg.secrets;
  prepareSecrets = pkgs.writeShellScript "nixfleet-secrets-prepare" ''
    set -euo pipefail
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.findutils ]}
    install -d -m 0711 -o root -g root /var/lib/nixfleet ${secretDirectory}
    # Protect retained or previously rendered files before exposing directory listings.
    find ${secretDirectory} -maxdepth 1 -type f -exec chmod go-rwx -- {} +
    for identity in ${lib.escapeShellArg cfg.roleIdFile} ${lib.escapeShellArg cfg.secretIdFile}; do
      if [ -f "$identity" ]; then
        chmod go-rwx -- "$identity"
      fi
    done
    ${lib.concatMapStringsSep "\n" (secret:
      "${pkgs.runtimeShell} ${./secrets-link.sh} "
      + lib.escapeShellArgs [ secret.file secret.destination secret.owner secret.group secret.mode ]
    ) secrets}
    chmod 0755 /var/lib/nixfleet ${secretDirectory}
  '';
  agentConfig = pkgs.writeText "nixfleet-secrets.json" (builtins.toJSON ({
    vault.address = cfg.address;
    auto_auth = {
      method = [{
        type = "approle";
        config = {
          role_id_file_path = cfg.roleIdFile;
          secret_id_file_path = cfg.secretIdFile;
          # Keep the identity available across agent restarts and host reboots.
          remove_secret_id_file_after_reading = false;
        };
      }];
    } // lib.optionalAttrs (secrets == [ ]) {
      # Auto-auth requires a sink when there are no templates to consume its token.
      sink = [{
        type = "file";
        config = {
          path = "/run/nixfleet-secrets/token";
          mode = 384; # 0600 in decimal.
        };
      }];
    };
    template_config.static_secret_render_interval = cfg.interval;
  } // lib.optionalAttrs (secrets != [ ]) {
    template = map (secret: {
      destination = secret.file;
      contents = "{{ define \"content\" }}${secret.template}{{ end }}"
        + "{{ with secret ${builtins.toJSON secret.path} }}{{ template \"content\" .Data.data }}{{ end }}";
      error_on_missing_key = true;
      perms = secret.mode;
      user = secret.owner;
      group = secret.group;
      backup = false;
    }) secrets;
  }));
in
{
  options.nixfleet.services.secrets = {
    enable = lib.mkEnableOption "persistent secret files from OpenBao";

    address = lib.mkOption {
      type = lib.types.str;
      description = "OpenBao server address.";
    };

    roleIdFile = lib.mkOption {
      type = absolutePath;
      default = "/var/lib/nixfleet/role-id";
      description = "Runtime path to the locally provisioned AppRole role ID, outside the Nix store.";
    };

    secretIdFile = lib.mkOption {
      type = absolutePath;
      default = "/var/lib/nixfleet/secret-id";
      description = "Runtime path to the locally provisioned AppRole secret ID, outside the Nix store.";
    };

    interval = lib.mkOption {
      type = lib.types.str;
      default = "3m";
      description = "Polling interval for static KV-v2 secrets.";
    };

    secrets = lib.mkOption {
      default = { };
      description = "Persistent files rendered from OpenBao KV-v2 secrets.";
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          path = lib.mkOption {
            type = lib.types.str;
            example = "kv/data/nixfleet/shared/example";
            description = "KV-v2 API path, including the mount and /data/.";
          };
          destination = lib.mkOption {
            type = absolutePath;
            description = "Absolute consumer symlink pointing to /var/lib/nixfleet/secrets/<name>; not managed through environment.etc.";
          };
          template = lib.mkOption {
            type = lib.types.str;
            default = "{{ .value }}";
            example = "psk={{ .psk }}\n";
            description = "Consul Template content with the KV-v2 data fields as its context. Preserve whitespace as needed.";
          };
          owner = lib.mkOption {
            type = lib.types.str;
            default = "root";
            description = "Owner of the rendered file.";
          };
          group = lib.mkOption {
            type = lib.types.str;
            default = "root";
            description = "Group of the rendered file.";
          };
          mode = lib.mkOption {
            type = lib.types.strMatching "0[0-7]{3}";
            default = "0400";
            description = "Permissions of the rendered file.";
          };
        };
      });
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = builtins.length (lib.unique (map (s: s.destination) secrets)) == builtins.length secrets;
        message = "nixfleet.services.secrets destinations must be unique.";
      }
      {
        assertion = builtins.all (name: builtins.match "[a-zA-Z0-9][a-zA-Z0-9_.-]*" name != null) (builtins.attrNames cfg.secrets);
        message = "nixfleet.services.secrets names must be simple filenames using letters, digits, dots, underscores and hyphens.";
      }
      {
        assertion = builtins.all (s: s.destination != secretDirectory && !(lib.hasPrefix "${secretDirectory}/" s.destination)) secrets;
        message = "nixfleet.services.secrets destinations must be outside /var/lib/nixfleet/secrets.";
      }
    ];

    # Links are prepared during activation, independently of agent availability.
    system.activationScripts.nixfleetSecrets = {
      deps = [ "users" ];
      text = ''
        ${pkgs.runtimeShell} ${./secrets-activation-log.sh} ${pkgs.util-linux}/bin/logger ${prepareSecrets}
      '';
    };

    systemd.services.nixfleet-secrets = {
      description = "OpenBao persistent secret file updater";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      unitConfig.ConditionFileNotEmpty = [ cfg.roleIdFile cfg.secretIdFile ];
      path = [ pkgs.getent ];
      environment = {
        BAO_ADDR = cfg.address;
        VAULT_ADDR = cfg.address;
      };
      # Consumers have no dependencies on this background updater.
      serviceConfig = {
        ExecStart = "${pkgs.openbao}/bin/bao agent -config=${agentConfig}";
        RuntimeDirectory = "nixfleet-secrets";
        RuntimeDirectoryMode = "0755";
        UMask = "0077";
        Restart = "always";
        RestartSec = "30s";
        KillSignal = "SIGINT";
      };
      # Templates may leave unchanged files untouched; repair their permissions
      # even when OpenBao is unavailable. Never create or truncate secret files.
      preStart = lib.concatMapStringsSep "\n" (secret: ''
        if [ -f ${lib.escapeShellArg secret.file} ]; then
          chmod ${lib.escapeShellArg secret.mode} ${lib.escapeShellArg secret.file}
          chown ${lib.escapeShellArg "${secret.owner}:${secret.group}"} ${lib.escapeShellArg secret.file}
        fi
      '') secrets;
    };

    systemd.paths.nixfleet-secrets = {
      description = "Start OpenBao agent after identity provisioning";
      wantedBy = [ "multi-user.target" ];
      pathConfig = {
        PathChanged = [ cfg.roleIdFile cfg.secretIdFile ];
        Unit = "nixfleet-secrets.service";
      };
    };
  };
}
