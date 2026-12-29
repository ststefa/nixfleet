{ pkgs, nixpkgs }:

let
  lib = nixpkgs.lib;
  evaluate = extra: (lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../modules/common/firewall.nix
      ../modules/services/caddy.nix
      ../modules/roles/incus
      { system.stateVersion = "26.05"; }
      extra
    ];
  }).config;
  disabled = evaluate { };
  enabled = evaluate {
    nixfleet.roles.incus = {
      enable = true;
      storagePath = "/data/incus";
      bridgeAddress = "10.77.42.1/24";
      managementInterface = "enp1s0";
      managementSubnet = "192.168.11.0/24";
      publicHost = "incus.example.org";
      oidcIssuer = "https://identity.example.org/incus";
      oidcClientId = "example-client";
      oidcScopes = [ "openid" "incus" "groups" ];
      oidcClaim = "preferred_username";
      adminGroup = "ics_admin";
      userGroup = "ics_user";
      guestGroup = "ics_guest";
    };
    networking.firewall.filterForward = true;
  };
in
assert !disabled.virtualisation.incus.enable;
assert enabled.virtualisation.incus.ui.enable;
assert enabled.virtualisation.incus.preseed.storage_pools == [{
  name = "default";
  driver = "dir";
  config.source = "/data/incus";
}];
assert lib.elem "/data/incus" enabled.systemd.services.incus.unitConfig.RequiresMountsFor;
assert enabled.services.caddy.enable;
assert !(lib.elem "incus-admin" enabled.users.users.caddy.extraGroups);
assert enabled.virtualisation.incus.preseed.config."core.https_address" == "127.0.0.1:8443";
assert enabled.virtualisation.incus.preseed.config."core.https_trusted_proxy" == "127.0.0.1";
assert enabled.virtualisation.incus.preseed.config."oidc.client.id" == "example-client";
assert enabled.virtualisation.incus.preseed.config."oidc.scopes" == "openid,incus,groups";
assert enabled.virtualisation.incus.preseed.config."oidc.claim" == "preferred_username";
assert enabled.virtualisation.incus.preseed.config."authorization.client.oidc" == "scriptlet";
assert (builtins.head enabled.virtualisation.incus.preseed.projects).config.restricted == "true";
assert (builtins.head enabled.virtualisation.incus.preseed.projects).config."features.networks" == "false";
assert lib.hasInfix "tls_trust_pool file /var/lib/incus/server.crt" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "tls_server_name 127.0.0.1" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "reverse_proxy https://127.0.0.1:8443" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "header_up Host {host}" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "proxy_protocol v1" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "versions 1.1" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "keepalive off" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert !(lib.hasInfix "8443" enabled.networking.firewall.extraInputRules);
assert lib.hasInfix ''iifname { "incusbr0" } udp dport { 53, 67 }'' enabled.networking.firewall.extraInputRules;
assert lib.hasInfix ''iifname "incusbr0" oifname "enp1s0"'' enabled.networking.firewall.extraForwardRules;
pkgs.runCommand "nixfleet-incus-tests" { nativeBuildInputs = [ pkgs.starlark ]; } ''
  cat ${pkgs.writeText "incus-authorization.star" enabled.virtualisation.incus.preseed.config."authorization.scriptlet"} ${./incus-authorization-test.star} > policy-test.star
  starlark policy-test.star
  touch "$out"
''
