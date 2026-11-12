{ config, lib, pkgs, inputs, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    inputs.comin.nixosModules.comin
    ./comin-reboot.nix
    (lib.mkAliasOptionModule
      [ "nixfleet" "services" "comin" "deployConfirmer" ]
      [ "services" "comin" "deployConfirmer" ])
  ];

  # Deploy automatically unless a host explicitly requires confirmation.
  nixfleet.services.comin.deployConfirmer.mode = lib.mkDefault "without";

  environment.etc."nixos/README".text = ''
    This directory is intentionally cleared after the system has been commissioned in comin.
    Changes happen through ${(builtins.head config.services.comin.remotes).url}
  '';

  nixfleet.common.shell.shellAliases = lib.mapAttrs (_: lib.mkDefault) {
    cost = "sudo comin status";
    colo = "sudo journalctl -fu comin";
  };

  programs.ssh.knownHosts."jo.nom.cx" = {
    hostNames = [ "jo.nom.cx" ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMh50PXcm92lXcxtX7HY0OEwk7r1TWkcNKrHDDH0r+Bn";
  };

  services.comin = {
    enable = true;
    package = inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin;
    hostname = config.networking.hostName;

    remotes = [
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
      deployment_boot_entry_capacity = 10;
      deployment_successful_capacity = 10;
      deployment_any_capacity = 20;
    };

    exporter = {
      listen_address = "0.0.0.0";
      openFirewall = true;
    };
  };

  # Comin owns deployments; keep the independent NixOS upgrade timer disabled.
  system.autoUpgrade.enable = false;

  systemd.services.comin-ssh-key = {
    description = "Prepare the host's comin SSH deploy key";
    before = [ "comin.service" ];
    requiredBy = [ "comin.service" ];
    # Restarting this required oneshot would stop comin during its own switch.
    # Apply bootstrap changes on the next boot or an explicit coordinated restart.
    restartIfChanged = false;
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
      # ssh-keygen may include the stored comment; retain only type and key data.
      read -r comin_key_type comin_key_data _comin_key_comment <<< "$comin_public_key"
      printf '%s %s %s\n' "$comin_key_type" "$comin_key_data" "comin@${config.networking.hostName}" \
        > "$comin_key.pub"
      chmod 0644 "$comin_key.pub"
    '';
  };
}
