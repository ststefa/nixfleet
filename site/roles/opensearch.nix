{ lib, ... }:

# Shared Home-RZ parameters. Hosts enable roles and override values as needed.
{
  nixfleet.roles.opensearch = {
    client.endpoint = lib.mkDefault "obs.heldenzeit.net:6000";
    server = {
      clusterName = lib.mkDefault "nixfleet-logs";
      oidc = {
        discoveryUrl = lib.mkDefault "https://bao.heldenzeit.net/v1/identity/oidc/provider/opensearch/.well-known/openid-configuration";
        scopes = lib.mkDefault [ "openid" "groups" "opensearch" ];
        groups = {
          admin = lib.mkDefault "osd_admin";
          user = lib.mkDefault "osd_user";
          guest = lib.mkDefault "osd_guest";
        };
      };
    };
  };
}
