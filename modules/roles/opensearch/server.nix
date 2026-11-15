{ config, lib, pkgs, options, mainUser, ... }:

let
  cfg = config.nixfleet.roles.opensearch.server;
  backend = config.services.opensearch.package;
  inherit (import ./paths.nix) dashboardsDir;
  tls = cfg.dashboards.publicUrl != null;
in
{
  imports = [
    ../../common/firewall-rules.nix
    ./backend.nix
    ./dashboards.nix
    ./security.nix
    ./vector.nix
    ./indices.nix
  ];

  options.nixfleet.roles.opensearch.server = {
    enable = lib.mkEnableOption "OpenSearch, Dashboards and the Vector aggregator";
    clusterName = lib.mkOption {
      type = lib.types.str;
      default = "opensearch";
      description = "OpenSearch cluster name.";
    };
    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/data/opensearch";
      description = "Persistent OpenSearch data directory.";
    };
    vectorDataDir = lib.mkOption {
      type = lib.types.str;
      default = "/data/vector";
      description = "Persistent Vector buffers, checkpoints and rejected events.";
    };
    heap = lib.mkOption {
      type = lib.types.strMatching "[1-9][0-9]*[mg]";
      default = "4g";
      description = "OpenSearch initial and maximum JVM heap.";
    };
    retentionDays = lib.mkOption { type = lib.types.ints.positive; default = 90; };
    bufferBytes = lib.mkOption { type = lib.types.ints.positive; default = 4 * 1024 * 1024 * 1024; };
    vectorPort = lib.mkOption { type = lib.types.port; default = 6000; };
    syslogPort = lib.mkOption { type = lib.types.port; default = 514; };
    dashboards = {
      publicUrl = lib.mkOption {
        type = lib.types.nullOr (lib.types.strMatching "https://[^/]+(:[0-9]+)?");
        default = null;
        description = "External HTTPS origin. Null keeps Dashboards on localhost:5601 over HTTP.";
      };
      certificateFile = lib.mkOption {
        type = lib.types.str;
        default = "${dashboardsDir}/tls/fullchain.pem";
      };
      keyFile = lib.mkOption {
        type = lib.types.str;
        default = "${dashboardsDir}/tls/privkey.pem";
      };
    };
    oidc = {
      enable = lib.mkEnableOption "OpenBao OIDC login";
      discoveryUrl = lib.mkOption {
        type = lib.types.str;
        description = "OIDC provider metadata URL, supplied by site configuration when OIDC is enabled.";
      };
      subjectKey = lib.mkOption {
        type = lib.types.str;
        default = "sub";
        description = "ID token claim used as the OpenSearch username. Must contain a nonempty, unique username.";
      };
      scopes = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "openid" ];
        description = "OIDC scopes requested by Dashboards.";
      };
      groups = lib.genAttrs [ "admin" "user" "guest" ] (name: lib.mkOption {
        type = lib.types.str;
        description = "OIDC group name mapped to the ${name} role when OIDC is enabled.";
      });
      clientIdFile = lib.mkOption { type = lib.types.str; default = "${dashboardsDir}/oidc/client-id"; };
      clientSecretFile = lib.mkOption { type = lib.types.str; default = "${dashboardsDir}/oidc/client-secret"; };
    };
  };

  config = lib.mkMerge [
    { assertions = [{
      assertion = !cfg.enable || options.services ? opensearch-dashboards;
      message = "The OpenSearch server role requires NixOS 26.05 or newer.";
    }]; }
    (lib.optionalAttrs (options.services ? opensearch-dashboards) (lib.mkIf cfg.enable {
      assertions = [
        { assertion = pkgs.stdenv.hostPlatform.system == "x86_64-linux"; message = "The pinned OpenSearch server package supports x86_64-linux only."; }
        { assertion = lib.hasPrefix "/" cfg.dataDir && lib.hasPrefix "/" cfg.vectorDataDir; message = "OpenSearch data directories must be absolute paths."; }
        { assertion = !cfg.oidc.enable || tls; message = "OpenSearch OIDC requires dashboards.publicUrl and an HTTPS certificate."; }
        { assertion = backend.version == config.services.opensearch-dashboards.package.version; message = "OpenSearch and Dashboards versions must match."; }
      ];

      users.groups = { opensearch = { }; opensearch-dashboards = { }; vector = { }; };
      users.users = lib.genAttrs [ "opensearch" "opensearch-dashboards" "vector" ] (name: {
        isSystemUser = true;
        group = name;
      });
      systemd.tmpfiles.rules = [
        "d ${dashboardsDir} 0711 opensearch-dashboards opensearch-dashboards -"
        "d ${dashboardsDir}/tls 2750 ${mainUser} opensearch-dashboards -"
        "d ${dashboardsDir}/oidc 0700 opensearch-dashboards opensearch-dashboards -"
        "e ${cfg.vectorDataDir}/rejected - - - 14d"
      ];

      nixfleet.common.firewall.rules = {
        opensearch_ingest = {
          allowedTCPPorts = [ cfg.vectorPort cfg.syslogPort ];
          allowedUDPPorts = [ cfg.syslogPort ];
        };
        http.allowedTCPPorts = lib.mkDefault (lib.optional tls 443);
      };
    }))
  ];
}
