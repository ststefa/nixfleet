{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.roles.opensearch.server;
  inherit (import ./paths.nix) pkiDir;
in
{
  config = lib.mkIf cfg.enable {
    services.opensearch = {
      enable = true;
      dataDir = cfg.dataDir;
      extraJavaOptions = [ "-Xms${cfg.heap}" "-Xmx${cfg.heap}" ];
      settings = {
        "cluster.name" = cfg.clusterName;
        "node.name" = config.networking.hostName;
        "network.host" = "127.0.0.1";
        "discovery.type" = "single-node";
      };
    };
    systemd.services.opensearch = {
      requires = [ "opensearch-bootstrap.service" ];
      after = [ "opensearch-bootstrap.service" ];
      unitConfig.RequiresMountsFor = [ cfg.dataDir ];
      # The native readiness probe assumes unauthenticated HTTP.
      serviceConfig.ExecStartPost = lib.mkForce (pkgs.writeShellScript "opensearch-ready" ''
        for attempt in $(seq 1 180); do
          status=$(${pkgs.curl}/bin/curl --silent --output /dev/null --write-out '%{http_code}' \
            --connect-timeout 2 --max-time 5 --cacert ${pkiDir}/ca.pem https://localhost:9200 || true)
          case "$status" in 200|401|503) exit 0 ;; esac
          sleep 1
        done
        echo "OpenSearch did not open its HTTPS endpoint" >&2
        exit 1
      '');
      serviceConfig.TimeoutStartSec = lib.mkForce "5min";
    };
  };
}
