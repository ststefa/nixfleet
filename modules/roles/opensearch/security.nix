{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.roles.opensearch.server;
  inherit (import ./paths.nix) bootstrapDir pkiDir dashboardsDir;
  json = pkgs.formats.json { };
  backend = config.services.opensearch.package;
  securityConfig = json.generate "opensearch-security.json" {
    _meta = { type = "config"; config_version = 2; };
    config.dynamic = {
      kibana.server_username = "kibanaserver";
      authc = {
        basic_internal_auth_domain = {
          http_enabled = true;
          transport_enabled = false;
          order = 1;
          http_authenticator = { type = "basic"; challenge = true; };
          authentication_backend.type = "intern";
        };
      } // lib.optionalAttrs cfg.oidc.enable {
        openid = {
          http_enabled = true;
          transport_enabled = false;
          order = 0;
          http_authenticator = {
            type = "openid";
            challenge = false;
            config = {
              openid_connect_url = cfg.oidc.discoveryUrl;
              subject_key = cfg.oidc.subjectKey;
              roles_key = "groups";
              openid_connect_idp = {
                enable_ssl = true;
                verify_hostnames = true;
                # Java requires standard PEM, without OpenSSL trust attributes.
                pemtrustedcas_filepath = "${pkgs.cacert}/etc/ssl/certs/ca-no-trust-rules-bundle.crt";
              };
            };
          };
          authentication_backend.type = "noop";
        };
      };
    };
  };
  securityRoles = json.generate "opensearch-roles.json" {
    vector_writer = {
      cluster_permissions = [ "cluster_monitor" "cluster_composite_ops" ];
      index_permissions = [{ index_patterns = [ "logs-system-*" "logs-firewall-*" "logs-system" "logs-firewall" ]; allowed_actions = [ "write" ]; }];
    };
    log_reader = {
      cluster_permissions = [ "cluster_composite_ops_ro" "cluster_monitor" ];
      index_permissions = [{ index_patterns = [ "logs-system-*" "logs-firewall-*" ]; allowed_actions = [ "read" "indices_monitor" ]; }];
      tenant_permissions = [{ tenant_patterns = [ "global_tenant" ]; allowed_actions = [ "kibana_all_write" ]; }];
    };
    log_guest = {
      cluster_permissions = [ "cluster_composite_ops_ro" "cluster_monitor" ];
      index_permissions = [{
        index_patterns = [ "logs-system-*" "logs-firewall-*" ".kibana*" ];
        allowed_actions = [ "read" "indices_monitor" ];
      }];
      tenant_permissions = [{ tenant_patterns = [ "global_tenant" ]; allowed_actions = [ "kibana_all_read" ]; }];
    };
  };
  securityMappings = json.generate "opensearch-role-mappings.json" {
    all_access = { backend_roles = [ "admin" ] ++ lib.optional cfg.oidc.enable cfg.oidc.groups.admin; };
    kibana_server.users = [ "kibanaserver" ];
    kibana_user.backend_roles = lib.optionals cfg.oidc.enable [ cfg.oidc.groups.admin cfg.oidc.groups.user ];
    log_reader.backend_roles = lib.optionals cfg.oidc.enable [ cfg.oidc.groups.user ];
    log_guest.backend_roles = lib.optionals cfg.oidc.enable [ cfg.oidc.groups.guest ];
    kibana_read_only.backend_roles = lib.optionals cfg.oidc.enable [ cfg.oidc.groups.guest ];
    vector_writer.users = [ "vector" ];
  };
  python = pkgs.python3.withPackages (p: [ p.bcrypt p.pyyaml ]);
  commonEnvironment = {
    BOOTSTRAP_DIR = bootstrapDir;
    PKI_DIR = pkiDir;
    OPENSEARCH_DATA = cfg.dataDir;
    VECTOR_DATA = cfg.vectorDataDir;
    DASHBOARDS_DIR = dashboardsDir;
  };
in
{
  config = lib.mkIf cfg.enable {
    services.opensearch.settings = {
      "plugins.security.disabled" = false;
      "plugins.security.ssl.transport.pemcert_filepath" = "tls/node.pem";
      "plugins.security.ssl.transport.pemkey_filepath" = "tls/node-key.pem";
      "plugins.security.ssl.transport.pemtrustedcas_filepath" = "tls/ca.pem";
      "plugins.security.ssl.http.enabled" = true;
      "plugins.security.ssl.http.pemcert_filepath" = "tls/node.pem";
      "plugins.security.ssl.http.pemkey_filepath" = "tls/node-key.pem";
      "plugins.security.ssl.http.pemtrustedcas_filepath" = "tls/ca.pem";
      "plugins.security.authcz.admin_dn" = [ "CN=opensearch-admin" ];
      "plugins.security.nodes_dn" = [ "CN=opensearch-node" ];
      "plugins.security.restapi.roles_enabled" = [ "all_access" ];
    };
    systemd.services.opensearch-bootstrap = {
      description = "Prepare persistent OpenSearch credentials and local TLS";
      unitConfig.RequiresMountsFor = [ cfg.dataDir cfg.vectorDataDir ];
      before = [ "opensearch.service" ];
      environment = commonEnvironment // { CREDENTIAL_SCRIPT = "${./files/bootstrap.py}"; };
      path = [ pkgs.openssl pkgs.coreutils pkgs.findutils pkgs.gnugrep python ];
      serviceConfig = { Type = "oneshot"; UMask = "0077"; };
      script = builtins.readFile ./files/bootstrap.sh;
    };
    systemd.services.opensearch-config = {
      description = "Apply managed OpenSearch security, templates and retention";
      wantedBy = [ "multi-user.target" ];
      requires = [ "opensearch.service" ];
      after = [ "opensearch.service" ];
      partOf = [ "opensearch.service" ];
      unitConfig.ConditionFileNotEmpty = lib.optional cfg.oidc.enable cfg.oidc.clientIdFile;
      restartTriggers = [ securityConfig securityRoles securityMappings ];
      environment = commonEnvironment // {
        OPENSEARCH_PACKAGE = toString backend;
        JAVA_HOME = toString pkgs.jre_headless;
        SECURITY_CONFIG = toString securityConfig;
        SECURITY_ROLES = toString securityRoles;
        SECURITY_MAPPINGS = toString securityMappings;
        OIDC_CLIENT_ID_FILE = if cfg.oidc.enable then cfg.oidc.clientIdFile else "";
      };
      path = [ pkgs.bash pkgs.coreutils pkgs.curl pkgs.jq python ];
      serviceConfig = { Type = "oneshot"; RemainAfterExit = true; UMask = "0077"; TimeoutStartSec = "5min"; };
      script = builtins.readFile ./files/provision.sh;
    };
  };
}
