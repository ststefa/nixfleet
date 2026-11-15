{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.services.comin.reboot;
  immediate = cfg.at == null;
  check = pkgs.writeShellApplication {
    name = "comin-reboot-check";
    runtimeInputs = [ config.services.comin.package pkgs.coreutils pkgs.jq pkgs.systemd ];
    text = builtins.readFile ./comin-reboot.sh;
  };
  trigger = pkgs.writeShellScript "comin-reboot-trigger" ''
    set -euo pipefail
    if [ "''${COMIN_PHASE:-}" = deploy ] && [ "''${COMIN_STATUS:-}" = done ]; then
      ${pkgs.systemd}/bin/systemctl --no-block start comin-reboot.service
    fi
  '';
in
{
  options.nixfleet.services.comin.reboot = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Automatically reboot after a successful comin deployment when required.";
    };
    at = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = null;
      example = "*-*-* 04:00:00";
      description = ''
        A systemd OnCalendar expression for checking whether a reboot is needed.
        Null reboots immediately after deployment. Times use the host timezone
        unless the expression specifies another timezone. Missed times are not
        caught up after boot.
      '';
    };
  };

  config = lib.mkIf (config.services.comin.enable && cfg.enable) {
    services.comin.postDeploymentCommand = lib.mkIf immediate trigger;

    # Also handle a pending reboot when the agent restarts or this module is first installed.
    systemd.services.comin.postStart = lib.mkIf immediate ''
      ${pkgs.systemd}/bin/systemctl --no-block start comin-reboot.service
    '';

    systemd.services.comin-reboot = {
      description = "Reboot after a successful comin deployment if required";
      after = [ "comin.service" ];
      environment.COMIN_REBOOT_WAIT_SECONDS = if immediate then "60" else "0";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe check;
        TimeoutStartSec = "90s";
      };
    };

    systemd.timers.comin-reboot = lib.mkIf (!immediate) {
      description = "Check for a required comin reboot at the configured time";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.at;
        AccuracySec = "1s";
        RandomizedDelaySec = 0;
        Persistent = false;
      };
    };
  };
}
