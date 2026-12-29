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
      clientCAFile = "/var/lib/caddy/tls/incus.example.org/client-ca.pem";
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
assert lib.elem "incus-admin" enabled.users.users.caddy.extraGroups;
assert lib.hasInfix "mode require_and_verify" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "trust_pool file /var/lib/caddy/tls/incus.example.org/client-ca.pem" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert lib.hasInfix "reverse_proxy unix//var/lib/incus/unix.socket" enabled.services.caddy.virtualHosts."incus.example.org".extraConfig;
assert !(lib.hasInfix "8443" enabled.networking.firewall.extraInputRules);
assert lib.hasInfix ''iifname { "incusbr0" } udp dport { 53, 67 }'' enabled.networking.firewall.extraInputRules;
assert lib.hasInfix ''iifname "incusbr0" oifname "enp1s0"'' enabled.networking.firewall.extraForwardRules;
pkgs.writeText "nixfleet-incus-tests.json" (builtins.toJSON { tested = [ "disabled role" "pool mount" "Caddy client authentication" "bridge DNS and DHCP" "forward filtering" ]; })
