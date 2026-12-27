# HTTPS reverse proxy

Enable `nixfleet.services.caddy.enable` on a host to serve HTTP applications through Caddy. The integration uses the native `services.caddy` options and opens TCP ports 80 and 443 through the shared HTTP firewall rule.

Define a virtual host for each public name. For example, with externally provisioned certificate files:

```nix
nixfleet.services.caddy = {
  enable = true;
  virtualHosts."app.example.org".extraConfig = ''
    tls /var/lib/caddy/tls/app.example.org/fullchain.pem /var/lib/caddy/tls/app.example.org/privkey.pem
    reverse_proxy 127.0.0.1:8080
  '';
};
```

The application should bind to loopback and know its public HTTPS URL when it generates redirects or secure cookies. Point DNS at the host, ensure the Caddy user can read both certificate files, and reload Caddy after replacing them. Keep private keys outside the Nix store. In my setup, an external Certbot hook distributes each certificate to `/var/lib/caddy/tls/<vhostname>/` and reloads Caddy. The directories are owned by the distribution account; Caddy reads the files through its group. Make sure that the certificates are in place before activating caddy or else it will fail to start.

Alternatively Caddy can manage certificates itself when DNS and ACME validation permit it. See [Caddy's automatic HTTPS documentation](https://caddyserver.com/docs/automatic-https) before choosing a challenge method. The native Caddy options support additional site configuration.
