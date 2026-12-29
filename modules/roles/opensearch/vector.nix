{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.roles.opensearch.server;
  inherit (import ./paths.nix) pkiDir;
  diskBuffer = {
    type = "disk";
    max_size = cfg.bufferBytes;
    when_full = "block";
  };
in
{
  config = lib.mkIf cfg.enable {
    services.vector = {
      enable = true;
      journaldAccess = true;
      settings = {
        data_dir = cfg.vectorDataDir;
        healthchecks.require_healthy = true;
        secret.backend = { type = "file"; path = "/var/lib/vector/opensearch-secrets.json"; };
        sources = {
          journal = import ./files/journal.nix { inherit pkgs; };
          agents = { type = "vector"; address = "0.0.0.0:${toString cfg.vectorPort}"; };
          syslog_tcp = { type = "syslog"; mode = "tcp"; address = "0.0.0.0:${toString cfg.syslogPort}"; };
          syslog_udp = { type = "syslog"; mode = "udp"; address = "0.0.0.0:${toString cfg.syslogPort}"; };
        };
        transforms.normalize = {
          type = "remap";
          inputs = [ "journal" "agents" "syslog_tcp" "syslog_udp" ];
          source = builtins.readFile ./files/normalize.vrl;
          drop_on_error = true;
          reroute_dropped = true;
        };
        sinks = {
          opensearch = {
            # Vector 0.59 uses the Elasticsearch-compatible sink for OpenSearch.
            type = "elasticsearch";
            inputs = [ "normalize" ];
            endpoints = [ "https://localhost:9200" ];
            api_version = "v7";
            mode = "bulk";
            bulk.index = "logs-{{ event.dataset }}";
            auth = { strategy = "basic"; user = "vector"; password = "SECRET[backend.password]"; };
            tls.ca_file = "${pkiDir}/ca.pem";
            acknowledgements.enabled = true;
            buffer = diskBuffer;
          };
          rejected = {
            type = "file";
            inputs = [ "normalize.dropped" ];
            path = "${cfg.vectorDataDir}/rejected/%Y-%m-%d.jsonl";
            encoding.codec = "json";
            buffer = diskBuffer;
          };
        };
      };
    };
    systemd.services.vector = {
      unitConfig.RequiresMountsFor = [ cfg.vectorDataDir ];
      requires = [ "opensearch-bootstrap.service" "opensearch-config.service" ];
      after = [ "opensearch-bootstrap.service" "opensearch-config.service" ];
      partOf = [ "opensearch-config.service" ];
      serviceConfig = {
        User = "vector";
        Group = "vector";
        DynamicUser = lib.mkForce false;
      };
    };
    services.journald = if lib.versionAtLeast lib.trivial.release "26.11" then {
      settings.Journal.Storage = "persistent";
    } else {
      extraConfig = lib.mkAfter "Storage=persistent";
    };
  };
}
