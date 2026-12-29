{ config, lib, pkgs, ... }:

{
  config = lib.mkIf config.services.caddy.enable {
    # Certbot on the external Certbot server connects to Caddy hosts to distribute certificates.
    users.users.caddy.openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDQXOTFjoks9PAgiKim5W0bZXJZeA3TNkgL+FHNX3JseDs07eC+NGnW8rLSVOu7LHboKb7s1aWqHRJIhN7j2hw0DMmGlXIZFwitV6EmiWMK4CLPCducEIGOVPmIbeHIKJKHkuKLPgiAJup3EE+R181AuE4tShWrUngQHU4ftcx/XK0dIs6h/olTHFA1wTdupJMkE2N/+5Z8WQvKjJEVcv23V6oGdKTKfYOFe1FVo//vgBc8Bwuih/7BDwBZmRM688vI635CujeKyBF5f72DApRhcNUiCa11ZXcPHpsIb1J+lAy3S72YXVSOkUjYSJAhJYLlmU/mbKiHrLA+igQCZ2z3 root@apume"
    ];

    # The existing hook uses SCP and reloads Caddy after installing certificates.
    users.users.caddy.shell = pkgs.bashInteractive;
    security.sudo.extraRules = [{
      users = [ "caddy" ];
      runAs = "root";
      commands = [{
        command = "/run/current-system/sw/bin/systemctl reload caddy";
        options = [ "NOPASSWD" ];
      }];
    }];

    # Caddy owns the directory used for externally supplied certificates.
    systemd.services.caddy.serviceConfig.StateDirectoryMode = "0755";
    systemd.tmpfiles.rules = [
      "d /var/lib/caddy 0755 caddy caddy -"
      "d /var/lib/caddy/tls 2755 caddy caddy -"
    ];
  };
}
