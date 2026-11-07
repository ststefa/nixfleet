{ config, lib, pkgs, ... }:

{
  programs.ssh.knownHosts."jo.nom.cx" = {
    hostNames = [ "jo.nom.cx" ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMh50PXcm92lXcxtX7HY0OEwk7r1TWkcNKrHDDH0r+Bn";
  };

  services.comin = {
    enable = true;
    hostname = config.networking.hostName;

    remotes = [
      {
        name = "origin";
        url = "ssh://forgejo@jo.nom.cx/nix/nixfleet.git";
        auth.username = "forgejo";
        auth.ssh_deploy_key_path = "/var/lib/comin/ssh/id_ed25519";
        #poller.period = 300;
        # Very quick for testing
        poller.period = 30;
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

    # Require confirmation unless a host explicitly enables automatic deployment.
    deployConfirmer.mode = lib.mkDefault "manual";
    retention = {
      deployment_boot_entry_capacity = 10;
      deployment_successful_capacity = 10;
      deployment_any_capacity = 20;
    };

    exporter = {
      listen_address = "0.0.0.0";
      openFirewall = true;
    };
  };

  system.autoUpgrade.enable = false;

  systemd.services.comin-ssh-key = {
    description = "Prepare the host's comin SSH deploy key";
    before = [ "comin.service" ];
    requiredBy = [ "comin.service" ];
    path = [ pkgs.coreutils pkgs.openssh ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      UMask = "0077";
    };
    script = ''
      set -euo pipefail
      comin_key=/var/lib/comin/ssh/id_ed25519

      install -d -m 0700 /var/lib/comin/ssh
      if [ ! -e "$comin_key" ] && [ ! -L "$comin_key" ]; then
        ssh-keygen -q -t ed25519 -N "" \
          -C "comin@${config.networking.hostName}" -f "$comin_key"
      fi

      # Preserve the private key; fail rather than replace an unreadable key.
      chmod 0600 "$comin_key"
      comin_public_key=$(ssh-keygen -y -P "" -f "$comin_key")
      printf '%s %s\n' "$comin_public_key" "comin@${config.networking.hostName}" \
        > "$comin_key.pub"
      chmod 0644 "$comin_key.pub"
    '';
  };
}
