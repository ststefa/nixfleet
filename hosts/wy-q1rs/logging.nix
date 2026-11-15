{ config, ... }:

let
  oidc = config.nixfleet.roles.opensearch.server.oidc;
in
{
  nixfleet.roles.opensearch.server = {
    enable = true;
    dashboards.publicUrl = "https://osd.heldenzeit.net";
    oidc.enable = true;
  };

  # Certbot on apume distributes certificates through the administrator account.
  users.users.rsq1.openssh.authorizedKeys.keys = [
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDQXOTFjoks9PAgiKim5W0bZXJZeA3TNkgL+FHNX3JseDs07eC+NGnW8rLSVOu7LHboKb7s1aWqHRJIhN7j2hw0DMmGlXIZFwitV6EmiWMK4CLPCducEIGOVPmIbeHIKJKHkuKLPgiAJup3EE+R181AuE4tShWrUngQHU4ftcx/XK0dIs6h/olTHFA1wTdupJMkE2N/+5Z8WQvKjJEVcv23V6oGdKTKfYOFe1FVo//vgBc8Bwuih/7BDwBZmRM688vI635CujeKyBF5f72DApRhcNUiCa11ZXcPHpsIb1J+lAy3S72YXVSOkUjYSJAhJYLlmU/mbKiHrLA+igQCZ2z3 root@apume"
  ];

  nixfleet.services.secrets.secrets = {
    opensearch-oidc-client-id = {
      path = "kv/data/nixfleet/hosts/wy-q1rs/opensearch";
      destination = oidc.clientIdFile;
      template = "{{ .client_id }}";
      owner = "opensearch-dashboards";
      group = "opensearch-dashboards";
      mode = "0400";
    };
    opensearch-oidc-client-secret = {
      path = "kv/data/nixfleet/hosts/wy-q1rs/opensearch";
      destination = oidc.clientSecretFile;
      template = "{{ .client_secret }}";
      owner = "opensearch-dashboards";
      group = "opensearch-dashboards";
      mode = "0400";
    };
  };
}
