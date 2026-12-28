{ config, lib, options, ... }:

# Shared Home-RZ defaults. Hosts can override values as needed.
{
  config = {
    nixfleet.roles.opensearch = {
      # The server collects its own journal; other hosts forward theirs by default.
      client.enable = lib.mkDefault (!config.nixfleet.roles.opensearch.server.enable);
      client.endpoint = lib.mkDefault "osd.heldenzeit.net:6000";
      server = {
        clusterName = lib.mkDefault "nixfleet-logs";
        oidc = {
          discoveryUrl = lib.mkDefault "https://bao.heldenzeit.net/v1/identity/oidc/provider/opensearch/.well-known/openid-configuration";
          subjectKey = lib.mkDefault "preferred_username";
          scopes = lib.mkDefault [ "openid" "groups" "opensearch" ];
          groups = {
            admin = lib.mkDefault "osd_admin";
            user = lib.mkDefault "osd_user";
            guest = lib.mkDefault "osd_guest";
          };
        };
      };
    };
  } // lib.optionalAttrs (options.services ? opensearch-dashboards) {
    services.opensearch-dashboards.settings = lib.mkIf config.nixfleet.roles.opensearch.server.enable {
      uiSettings.overrides = {
        dateFormat = lib.mkDefault "DD.MM.YYYY HH:mm:ss.SSS";
        dateNanosFormat = lib.mkDefault "DD.MM.YYYY HH:mm:ss.SSSSSSSSS";
        "dateFormat:dow" = lib.mkDefault "Monday";
      };
      opensearch_security.session.ttl = lib.mkDefault (8 * 60 * 60 * 1000);
    };
  };
}
