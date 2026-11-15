{ config, lib, ... }:

let
  ssh = config.services.openssh;
  firewall = config.networking.firewall;
in
{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [ ../common/firewall-rules.nix ] ++ map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "openssh" name ]
      [ "services" "openssh" name ]
  ) [ "enable" "settings" ];

  options.nixfleet.services.openssh.logFirewallConnections = lib.mkEnableOption
    "SSH firewall accept logging with CHAIN, ACTION and RULE metadata";

  config = lib.mkIf (ssh.enable && firewall.enable && ssh.ports != [ ]
    && config.nixfleet.services.openssh.logFirewallConnections) {
    assertions = [{
      assertion = !ssh.openFirewall;
      message = "OpenSSH firewall logging owns the SSH accept rule; services.openssh.openFirewall must be false.";
    }];

    # Disable builtin nix-openssh firewall handling and use nixfleet firewall instead. This allows to attach additional info to the event
    services.openssh.openFirewall = lib.mkDefault false;
    nixfleet.common.firewall.rules.ssh.allowedTCPPorts = ssh.ports;
  };
}
