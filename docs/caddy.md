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

The application should bind to loopback and know its public HTTPS URL when it generates redirects or secure cookies. Point DNS at the host, ensure the Caddy user can read both certificate files, and reload Caddy after replacing them. Keep private keys outside the Nix store. On wy-q1rs, the Certbot hook on apume distributes the Dashboards certificate to `/var/lib/caddy/tls` and reloads Caddy. The directory is owned by the distribution account; Caddy reads the files through its group.

Alternatively Caddy can manage certificates itself when DNS and ACME validation permit it. See [Caddy's automatic HTTPS documentation](https://caddyserver.com/docs/automatic-https) before choosing a challenge method. The native Caddy options support additional site configuration.
