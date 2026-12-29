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

  nixfleet.services.caddy = {
    enable = true;
    virtualHosts."osd.heldenzeit.net".extraConfig = ''
      tls /var/lib/caddy/tls/osd.heldenzeit.net/fullchain.pem /var/lib/caddy/tls/osd.heldenzeit.net/privkey.pem
      reverse_proxy 127.0.0.1:5601
    '';
  };

  # Preserve the existing certificate while moving distribution to the caddy account.
  systemd.tmpfiles.rules = [
    "d /var/lib/caddy/tls/osd.heldenzeit.net 2750 caddy caddy -"
    "z /var/lib/caddy/tls/osd.heldenzeit.net/fullchain.pem 0640 caddy caddy -"
    "z /var/lib/caddy/tls/osd.heldenzeit.net/privkey.pem 0640 caddy caddy -"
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
