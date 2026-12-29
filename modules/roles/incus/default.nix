{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.roles.incus;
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
    clientCAFile = lib.mkOption {
      type = lib.types.strMatching "/[A-Za-z0-9_./-]+";
      description = "PEM CA certificate used by Caddy to authenticate Incus clients.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
    virtualisation.incus = {
      enable = true;
      ui.enable = true;
      preseed = {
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
        profiles = [{
          name = "default";
          devices = {
            root = { type = "disk"; path = "/"; pool = "default"; };
            eth0 = { type = "nic"; name = "eth0"; network = "incusbr0"; };
          };
        }];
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
    # Caddy can administer Incus through the local socket; every accepted client
    # therefore has full administrative access and must pass client TLS checks.
    users.users.caddy.extraGroups = [ "incus-admin" ];
    nixfleet.services.caddy = {
      enable = true;
      virtualHosts.${cfg.publicHost}.extraConfig = ''
        tls /var/lib/caddy/tls/${cfg.publicHost}/fullchain.pem /var/lib/caddy/tls/${cfg.publicHost}/privkey.pem {
          client_auth {
            mode require_and_verify
            trust_pool file ${cfg.clientCAFile}
          }
        }
        @outside not remote_ip ${cfg.managementSubnet}
        respond @outside 403
        reverse_proxy unix//var/lib/incus/unix.socket
      '';
    };
    networking.firewall.extraForwardRules = lib.mkIf config.networking.firewall.filterForward ''
      iifname "incusbr0" oifname "${cfg.managementInterface}" counter accept
    '';
  };
}
