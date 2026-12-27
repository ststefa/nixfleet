{ config, lib, pkgs, options, ... }:

let
  cfg = config.nixfleet.roles.opensearch.server;
  inherit (import ./paths.nix) pkiDir dashboardsDir;
  tls = cfg.dashboards.publicUrl != null;
in
{
  config = lib.optionalAttrs (options.services ? opensearch-dashboards) (lib.mkIf cfg.enable {
    services.opensearch-dashboards = {
      enable = true;
      package = import ./packages/opensearch-dashboards { inherit pkgs; };
      settings = {
        server = {
          host = "127.0.0.1";
          port = 5601;
          ssl.enabled = false;
        };
        opensearch = {
          hosts = [ "https://localhost:9200" ];
          username = "kibanaserver";
          password._secret = "${dashboardsDir}/backend-password";
          ssl.certificateAuthorities = [ "${pkiDir}/ca.pem" ];
          requestHeadersAllowlist = [ "Authorization" "securitytenant" ];
        };
        opensearch_security = {
          cookie.secure = tls;
          cookie.isSameSite = "Lax";
          cookie.password._secret = "${dashboardsDir}/cookie-password";
          auth.type = if cfg.oidc.enable then [ "basicauth" "openid" ] else "basicauth";
          auth.multiple_auth_enabled = cfg.oidc.enable;
        } // lib.optionalAttrs cfg.oidc.enable {
          openid = {
            connect_url = cfg.oidc.discoveryUrl;
            client_id._secret = cfg.oidc.clientIdFile;
            client_secret._secret = cfg.oidc.clientSecretFile;
            scope = lib.concatStringsSep " " cfg.oidc.scopes;
            base_redirect_url = cfg.dashboards.publicUrl;
          };
        };
      };
    };
    systemd.services.opensearch-dashboards = {
      requires = [ "opensearch-bootstrap.service" "opensearch-config.service" ];
      after = [ "opensearch-bootstrap.service" "opensearch-config.service" ];
      unitConfig.ConditionFileNotEmpty = lib.optionals cfg.oidc.enable [ cfg.oidc.clientIdFile cfg.oidc.clientSecretFile ];
      serviceConfig = {
        DynamicUser = lib.mkForce false;
        StateDirectoryMode = "0711";
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };
  });
}
