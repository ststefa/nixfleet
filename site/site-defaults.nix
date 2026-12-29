# One nixfleet checkout manages one site. Import shared site policy explicitly.
{
  imports = [
    ./common/firewall.nix
    ./common/home.nix
    ./common/network.nix
    ./common/nix.nix
    ./common/packages.nix
    ./common/regional.nix
    ./common/shell.nix
    ./common/sudo.nix
    ./common/users.nix
    ./common/wireless.nix

    ./services/atuin.nix
    ./services/caddy.nix
    ./services/collectd.nix
    ./services/comin.nix
    ./services/locate.nix
    ./services/logind.nix
    ./services/openssh.nix
    ./services/resolved.nix
    ./services/secrets.nix

    ./roles/incus.nix
    ./roles/opensearch.nix
  ];
}
