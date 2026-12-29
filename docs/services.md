# Service and shell configuration

This guide describes shared shell settings and service integrations, including where to set site-wide preferences and host-specific overrides.

## Shell settings

Use [site shell policy](../site/common/shell.nix) for shared aliases and Bash history preferences. Keep service shortcuts with the service that provides them. Put machine-specific changes in the host configuration.

For example, `cost` shows Comin status and `colo` follows its journal. Inspect a host’s merged aliases with `just config <hostname> environment.shellAliases`. Open a new login shell after activation to pick up changes.

See [Atuin](#atuin-shell-history) for synchronized history and the [shell module](../modules/common/shell.nix) for native option aliases.

## Atuin shell history

Hosts on different NixOS releases can share [Atuin preferences](../site/services/atuin.nix). The [module](../modules/services/atuin.nix) chooses the shell integration for each release. A host can also use the CLI from unstable while keeping its base system pinned.

The shell selects the shared configuration through `ATUIN_CONFIG_DIR`. If a preference seems ineffective, start a new login shell and check that variable before editing a personal configuration file.

To opt out on one machine, set `nixfleet.services.atuin.enable = false;` in its host configuration.

## Monitoring with collectd

Collectd gathers host metrics and exposes them for Prometheus on TCP port 9103. The [site policy](../site/services/collectd.nix) selects the shared plugins. Add a machine-specific plugin in the host configuration.

The [service module](../modules/services/collectd.nix) also manages the firewall allowance. If the endpoint changes, keep the listener, firewall rule and Prometheus scrape target aligned.

When metrics disappear, check `systemctl status collectd` and test the endpoint locally before checking [network access](network.md) from the scraper.

## HTTPS reverse proxy

Enable `nixfleet.services.caddy.enable` on a host to serve HTTP applications through Caddy. The integration uses the native `services.caddy` options and opens TCP ports 80 and 443 through the shared HTTP firewall rule.

Virtual hosts write JSON access logs to the system journal by default. The OpenSearch client forwards them alongside other journal entries; the OpenSearch server also collects its own journal. In Dashboards, filter by `caddy.vhost: "app.example.org"` and `caddy.log_type: "access"` or `caddy.log_type: "error"`. The host field contains the requested host in lowercase without its port; aliases remain distinct. Caddy events without a request host use `caddy` as the host. A failed request can produce both an access event and an error event. Override a virtual host's native `logFormat` option to use a different destination.

Use `caddy.request.client_ip` to filter by Caddy's client IP and `caddy.request.method` for the HTTP method, for example `caddy.request.client_ip: "192.0.2.10" AND caddy.request.method: "GET"`. Caddy's client IP depends on its trusted proxy configuration. These fields are present only when the request contains the corresponding values.

Other searchable fields include `caddy.request.uri` (including query parameters), `caddy.request.path` (without query parameters), `caddy.request.protocol`, `caddy.response.status`, `caddy.response.size` in bytes and `caddy.duration` in seconds. Long URIs and paths above 8191 characters remain in the event but are not indexed as keyword values.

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

The site grants the external Certbot SSH key access to the `caddy` account on hosts with Caddy enabled. That account owns `/var/lib/caddy/tls` and may run `sudo systemctl reload caddy` without a password, matching the distribution hook. Configure the certificate server to connect as `caddy` for each host before switching an existing distribution away from its administrator account. On the Incus host, the `caddy` account also has full Incus administrative access; the Certbot key therefore grants that access too.

Alternatively Caddy can manage certificates itself when DNS and ACME validation permit it. See [Caddy's automatic HTTPS documentation](https://caddyserver.com/docs/automatic-https) before choosing a challenge method. The native Caddy options support additional site configuration.
