{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    inputs.comin.nixosModules.comin
    ./comin-reboot.nix
    # mkAliasOptionModule returns a module, so it belongs in imports.
    # The first list names our public alias; the second names the upstream target.
    # Each list is an attribute path: [ "a" "b" ] means a.b.
    # Alias the entire deployConfirmer submodule, including mode and
    # autoconfirm_duration, and reuse its upstream type and merge rules.
    # Definitions through the alias are forwarded with their priorities intact:
    # the host's normal "without" overrides our mkDefault "manual" below.
    # Both paths address the same setting, not two independent configurations.
    # Prefer the nixfleet path in hosts; incompatible values at equal priority
    # still cause the usual NixOS merge conflict if both paths are assigned.
    (lib.mkAliasOptionModule
      [ "nixfleet" "services" "comin" "deployConfirmer" ]
      [ "services" "comin" "deployConfirmer" ])
  ];

  # Require confirmation unless a host explicitly enables automatic deployment.
  nixfleet.services.comin.deployConfirmer.mode = lib.mkDefault "manual";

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
