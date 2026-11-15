{ pkgs, nixpkgs }:

let
  lib = nixpkgs.lib;
  evaluate = extra: (lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../modules/common/firewall.nix
      ../modules/services/openssh.nix
      { system.stateVersion = "26.05"; }
      extra
    ];
  }).config;
  valid = cfg: !lib.any (entry: !entry.assertion && lib.any
    (prefix: lib.hasPrefix prefix entry.message)
    [ "Firewall rule" "Named firewall" "OpenSSH firewall logging" ]
  ) cfg.assertions;
  base = evaluate {
    nixfleet.common.firewall.rules = {
      http.allowedTCPPorts = [ 443 80 443 ];
      app = {
        interfaces = [ "eth0" ];
        allowedTCPPorts = [ 12345 ];
        allowedUDPPorts = [ 12345 ];
      };
      disabled = { enable = false; allowedTCPPorts = [ 9999 ]; };
      quiet = { log = false; allowedTCPPorts = [ 8888 ]; };
      ranges = {
        allowedTCPPorts = [ 10001 ];
        allowedTCPPortRanges = [{ from = 10000; to = 10002; } { from = 10003; to = 10005; }];
      };
    };
  };
  rules = base.networking.firewall.extraInputRules;
  legacy = evaluate {
    nixfleet.common.firewall.allowedTCPPorts = [ 12345 ];
    nixfleet.common.firewall.allowedUDPPorts = [ 12346 ];
  };
  duplicate = evaluate {
    nixfleet.common.firewall.rules = {
      first.allowedTCPPorts = [ 12345 ];
      second.allowedTCPPortRanges = [{ from = 12340; to = 12350; }];
    };
  };
  disjoint = evaluate {
    nixfleet.common.firewall.rules = {
      first = { interfaces = [ "eth0" ]; allowedTCPPorts = [ 12345 ]; };
      second = { interfaces = [ "eth1" ]; allowedTCPPorts = [ 12345 ]; };
    };
  };
  nativeBypass = evaluate {
    nixfleet.common.firewall.rules.app = { interfaces = [ "eth0" ]; allowedUDPPorts = [ 12345 ]; };
    networking.firewall.interfaces."eth*".allowedUDPPorts = [ 12345 ];
  };
  nativeDisjoint = evaluate {
    nixfleet.common.firewall.rules.app = { interfaces = [ "eth0" ]; allowedUDPPorts = [ 12345 ]; };
    networking.firewall.interfaces.wlan0.allowedUDPPorts = [ 12345 ];
  };
  invertedRange = evaluate {
    nixfleet.common.firewall.rules.app.allowedTCPPortRanges = [{ from = 3000; to = 2000; }];
  };
  unsafeName = evaluate {
    nixfleet.common.firewall.rules."bad\"name".allowedTCPPorts = [ 12345 ];
  };
  ssh = evaluate {
    services.openssh = { enable = true; ports = [ 2222 ]; };
    nixfleet.services.openssh.logFirewallConnections = true;
  };
  sshNative = evaluate { services.openssh.enable = true; };
  merged = (lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../modules/common/firewall.nix
      { nixfleet.common.firewall.rules.http.allowedTCPPorts = lib.mkDefault [ 80 443 ]; }
      { nixfleet.common.firewall.rules.http.allowedTCPPorts = [ 443 ]; }
    ];
  }).config;
  # Port lists from independent module contributions use ordinary additive merging.
  additive = (lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../modules/common/firewall.nix
      { nixfleet.common.firewall.rules.http.allowedTCPPorts = [ 80 443 ]; }
      { nixfleet.common.firewall.rules.http.allowedTCPPorts = [ 443 ]; }
    ];
  }).config;
  additiveDefaults = (lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      ../modules/common/firewall.nix
      { nixfleet.common.firewall.rules.http.allowedTCPPorts = lib.mkDefault [ 80 443 ]; }
      { nixfleet.common.firewall.rules.http.allowedTCPPorts = lib.mkDefault [ 443 ]; }
    ];
  }).config;
in
assert valid base;
assert lib.hasInfix ''tcp dport { 80, 443 } counter log prefix "CHAIN=I ACTION=allow RULE=http " accept'' rules;
assert lib.hasInfix ''iifname { "eth0" } tcp dport { 12345 }'' rules;
assert lib.hasInfix ''iifname { "eth0" } udp dport { 12345 }'' rules;
assert lib.hasInfix "tcp dport { 10000-10005 }" rules;
assert lib.hasInfix "tcp dport { 8888 } counter accept" rules;
assert !(lib.hasInfix "9999" rules);
assert base.networking.firewall.allowedTCPPorts == [ ];
assert lib.hasInfix "RULE=common_tcp" legacy.networking.firewall.extraInputRules;
assert lib.hasInfix "RULE=common_udp" legacy.networking.firewall.extraInputRules;
assert !valid duplicate;
assert valid disjoint;
assert !valid nativeBypass;
assert valid nativeDisjoint;
assert !valid invertedRange;
assert !valid unsafeName;
assert valid ssh;
assert !ssh.services.openssh.openFirewall;
assert lib.hasInfix ''tcp dport { 2222 } counter log prefix "CHAIN=I ACTION=allow RULE=ssh " accept'' ssh.networking.firewall.extraInputRules;
assert sshNative.services.openssh.openFirewall;
assert lib.elem 22 sshNative.networking.firewall.allowedTCPPorts;
assert lib.hasInfix "tcp dport { 443 }" merged.networking.firewall.extraInputRules;
assert lib.hasInfix "tcp dport { 80, 443 }" additive.networking.firewall.extraInputRules;
assert lib.hasInfix "tcp dport { 80, 443 }" additiveDefaults.networking.firewall.extraInputRules;
pkgs.writeText "nixfleet-firewall-tests.json" (builtins.toJSON {
  inherit rules;
  tested = [ "TCP and UDP" "deduplication and interval merging" "interfaces" "overlap rejection"
    "native wildcard interface allowances" "enable and log switches" "safe rule names"
    "legacy lists" "SSH integration" "NixOS merge priorities" ];
})
