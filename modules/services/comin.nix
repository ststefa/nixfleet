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

  config = lib.mkMerge [
    {
      services.comin = {
        package = inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin;
        hostname = lib.mkDefault config.networking.hostName;
      };
    }
    (lib.mkIf config.services.comin.enable {
      environment.etc."nixos/README".text = ''
        This directory is intentionally cleared after the system has been commissioned in comin.
        Changes happen through ${(builtins.head config.services.comin.remotes).url}
      '';
      # Comin owns deployments; keep the independent NixOS upgrade timer disabled.
      system.autoUpgrade.enable = false;

      systemd.services.comin-ssh-key = {
        description = "Prepare the host's comin SSH deploy key";
        before = [ "comin.service" ];
        requiredBy = [ "comin.service" ];
        # Restarting this required oneshot would stop comin during its own switch.
        # Apply bootstrap changes on the next boot or an explicit coordinated restart.
        restartIfChanged = false;
        path = [ pkgs.coreutils pkgs.findutils pkgs.openssh ];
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
          find /var/lib/comin/ssh -maxdepth 1 -type f ! -name id_ed25519.pub -exec chmod go-rwx -- {} +
          chmod 0755 /var/lib/comin/ssh
          comin_public_key=$(ssh-keygen -y -P "" -f "$comin_key")
          # ssh-keygen may include the stored comment; retain only type and key data.
          read -r comin_key_type comin_key_data _comin_key_comment <<< "$comin_public_key"
          printf '%s %s %s\n' "$comin_key_type" "$comin_key_data" "comin@${config.networking.hostName}" \
            > "$comin_key.pub"
          chmod 0644 "$comin_key.pub"
        '';
      };
    })
  ];
}
