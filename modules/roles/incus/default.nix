{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.roles.incus;
  defaultDevices = {
    root = { type = "disk"; path = "/"; pool = "default"; };
    eth0 = { type = "nic"; name = "eth0"; network = "incusbr0"; };
  };
  authorizationScript = ''
    ADMIN_GROUP = ${builtins.toJSON cfg.adminGroup}
    USER_GROUP = ${builtins.toJSON cfg.userGroup}
    GUEST_GROUP = ${builtins.toJSON cfg.guestGroup}
  '' + builtins.readFile ./authorization.star;
in
{
  options.nixfleet.roles.incus = {
    enable = lib.mkEnableOption "an Incus virtual machine host";
    storagePath = lib.mkOption {
      type = lib.types.strMatching "/[A-Za-z0-9_./-]+";
      description = "Directory for the Incus storage pool on a mounted filesystem.";
    };
    bridgeAddress = lib.mkOption {
      type = lib.types.strMatching "[0-9.]+/[0-9]+";
      description = "IPv4 address and prefix of the Incus bridge.";
    };
    managementInterface = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9_.-]+";
      description = "Host interface receiving Incus API connections.";
    };
    managementSubnet = lib.mkOption {
      type = lib.types.strMatching "[0-9.]+/[0-9]+";
      description = "IPv4 subnet allowed to access Incus through Caddy.";
    };
    publicHost = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9.-]+";
      description = "DNS name of the Incus API and web UI.";
    };
    oidcIssuer = lib.mkOption {
      type = lib.types.str;
      description = "OpenID Connect issuer URL for Incus authentication.";
    };
    oidcClientId = lib.mkOption {
      type = lib.types.str;
      description = "Client ID of the public OpenID Connect application for Incus.";
    };
    oidcScopes = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "openid" ];
      description = "OpenID Connect scopes requested by Incus.";
    };
    oidcClaim = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional OpenID Connect claim to use as the Incus username.";
    };
    adminGroup = lib.mkOption {
      type = lib.types.str;
      description = "OpenID Connect group with full Incus administration rights.";
    };
    userGroup = lib.mkOption {
      type = lib.types.str;
      description = "OpenID Connect group allowed to manage the restricted lab project.";
    };
    guestGroup = lib.mkOption {
      type = lib.types.str;
      description = "OpenID Connect group allowed to view non-sensitive resources.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
    virtualisation.incus = {
      enable = true;
      ui.enable = true;
      preseed = {
        config = {
          "core.https_address" = "127.0.0.1:8443";
          "core.https_trusted_proxy" = "127.0.0.1";
          "oidc.issuer" = cfg.oidcIssuer;
          "oidc.client.id" = cfg.oidcClientId;
          "oidc.scopes" = lib.concatStringsSep "," cfg.oidcScopes;
          "authorization.client.oidc" = "scriptlet";
          "authorization.scriptlet" = authorizationScript;
        } // lib.optionalAttrs (cfg.oidcClaim != null) {
          "oidc.claim" = cfg.oidcClaim;
        };
        storage_pools = [{
          name = "default";
          driver = "dir";
          config.source = cfg.storagePath;
        }];
        networks = [{
          name = "incusbr0";
          type = "bridge";
          config = {
            "ipv4.address" = cfg.bridgeAddress;
            "ipv4.nat" = "true";
            "ipv6.address" = "none";
          };
        }];
        # Users can manage lab instances without changing host-sensitive settings.
        projects = [{
          name = "lab";
          config = {
            "restricted" = "true";
            "restricted.networks.access" = "incusbr0";
            "features.images" = "true";
            "features.profiles" = "true";
            "features.networks" = "false";
            "features.storage.volumes" = "true";
          };
        }];
        profiles = [
          { name = "default"; devices = defaultDevices; }
          { name = "default"; project = "lab"; devices = defaultDevices; }
        ];
      };
    };

    # Do not let a missing data mount silently place the pool on the root filesystem.
    systemd.services.incus = {
      unitConfig.RequiresMountsFor = [ cfg.storagePath ];
      serviceConfig.ExecStartPre = "${pkgs.coreutils}/bin/install -d -m 0711 ${cfg.storagePath}";
    };

    nixfleet.common.firewall.rules.incus_bridge = {
      interfaces = [ "incusbr0" ];
      allowedTCPPorts = [ 53 ];
      allowedUDPPorts = [ 53 67 ];
    };
    # Incus creates its server certificate before Caddy loads the trust pool.
    systemd.services.caddy = {
      requires = [ "incus.service" ];
      after = [ "incus.service" ];
    };
    nixfleet.services.caddy = {
      enable = true;
      virtualHosts.${cfg.publicHost}.extraConfig = ''
        tls /var/lib/caddy/tls/${cfg.publicHost}/fullchain.pem /var/lib/caddy/tls/${cfg.publicHost}/privkey.pem
        @outside not remote_ip ${cfg.managementSubnet}
        respond @outside 403
        reverse_proxy https://127.0.0.1:8443 {
          header_up Host {host}
          transport http {
            # PROXY metadata belongs to a connection, so do not reuse it for another client.
            proxy_protocol v1
            versions 1.1
            keepalive off
            # PROXY protocol uses a custom TLS dialer, so set the certificate name explicitly.
            tls_server_name 127.0.0.1
            tls_trust_pool file /var/lib/incus/server.crt
          }
        }
      '';
    };
    networking.firewall.extraForwardRules = lib.mkIf config.networking.firewall.filterForward ''
      iifname "incusbr0" oifname "${cfg.managementInterface}" counter accept
    '';
  };
}
