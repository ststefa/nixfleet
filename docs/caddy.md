# HTTPS reverse proxy

Enable `nixfleet.services.caddy.enable` on a host to serve HTTP applications through Caddy. The integration uses the native `services.caddy` options and opens TCP ports 80 and 443 through the shared HTTP firewall rule.

Define a virtual host for each public name. For example, with externally provisioned certificate files:

```nix
nixfleet.services.caddy = {
  enable = true;
  virtualHosts."app.example.org".extraConfig = ''
    tls /path/to/fullchain.pem /path/to/privkey.pem
    reverse_proxy 127.0.0.1:8080
  '';
};
```

The application should bind to loopback and know its public HTTPS URL when it generates redirects or secure cookies. Point DNS at the host, ensure the Caddy user can read both certificate files, and reload Caddy after replacing them. Keep private keys outside the Nix store. On wy-q1rs, the Certbot hook on apume distributes the Dashboards certificate to `/var/lib/caddy/tls` and reloads Caddy. The directory is owned by the account used for distribution, with group access for Caddy.

Alternatively Caddy can manage certificates itself when DNS and ACME validation permit it. See [Caddy's automatic HTTPS documentation](https://caddyserver.com/docs/automatic-https) before choosing a challenge method. The native Caddy options support additional site configuration.

## Migrate wy-q1rs

Before activating the new generation on wy-q1rs, prepare the certificate files. The existing group is temporary: activation creates the Caddy account and changes the directory and file group to `caddy`.

```sh
sudo install -d -o root -g root -m 0751 /var/lib/caddy
sudo install -d -o rsq1 -g opensearch-dashboards -m 2750 /var/lib/caddy/tls
sudo install -o rsq1 -g opensearch-dashboards -m 0640 /var/lib/opensearch-dashboards/tls/fullchain.pem /var/lib/caddy/tls/fullchain.pem
sudo install -o rsq1 -g opensearch-dashboards -m 0640 /var/lib/opensearch-dashboards/tls/privkey.pem /var/lib/caddy/tls/privkey.pem
```

Deploy the updated Puppet-managed Certbot hook on apume as part of the migration. Confirm `systemctl status caddy opensearch-dashboards`, the HTTPS response, the served certificate and OIDC login. Keep the old certificate files until the new path and renewal hook are verified.
