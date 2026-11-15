{ config, lib, ... }:

{
  services.comin.enable = lib.mkDefault true;
  nixfleet.services.comin.reboot.enable = lib.mkDefault true;

  # Deploy automatically unless a host explicitly requires confirmation.
  nixfleet.services.comin.deployConfirmer.mode = lib.mkDefault "without";

  nixfleet.common.shell.shellAliases = lib.mapAttrs (_: lib.mkDefault) {
    cost = "sudo comin status";
    colo = "sudo journalctl -fu comin";
  };

  programs.ssh.knownHosts."jo.nom.cx" = {
    hostNames = lib.mkDefault [ "jo.nom.cx" ];
    publicKey = lib.mkDefault "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMh50PXcm92lXcxtX7HY0OEwk7r1TWkcNKrHDDH0r+Bn";
  };

  services.comin = {
    remotes = lib.mkDefault [
      {
        name = "origin";
        url = "ssh://forgejo@jo.nom.cx/nix/nixfleet.git";
        auth.username = "forgejo";
        auth.ssh_deploy_key_path = "/var/lib/comin/ssh/id_ed25519";
        poller.period = 300;
        branches = {
          main = {
            name = "main";
            operation = "switch";
          };
          testing = {
            name = "testing-${config.networking.hostName}";
            operation = "test";
          };
        };
      }
    ];

    retention = {
      deployment_boot_entry_capacity = lib.mkDefault 10;
      deployment_successful_capacity = lib.mkDefault 10;
      deployment_any_capacity = lib.mkDefault 20;
    };

    exporter = {
      listen_address = lib.mkDefault "0.0.0.0";
      openFirewall = lib.mkDefault false;
    };
  };

  nixfleet.common.firewall.rules.comin = lib.mkIf config.services.comin.enable {
    allowedTCPPorts = [ config.services.comin.exporter.port ];
  };
}
