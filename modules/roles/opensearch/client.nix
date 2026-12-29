{ config, lib, pkgs, inputs, ... }:

let
  cfg = config.nixfleet.roles.opensearch.client;
  # Use one protocol version and a journalctl that can resume across boots,
  # including on hosts whose system Nixpkgs is still on 25.05.
  loggingPkgs = inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
in
{
  options.nixfleet.roles.opensearch.client = {
    enable = lib.mkEnableOption "journal forwarding to the OpenSearch server";
    endpoint = lib.mkOption {
      type = lib.types.strMatching "[^[:space:]]+:[0-9]+";
      description = "Vector server host:port, without a URL scheme. Transport is plaintext.";
    };
    bufferBytes = lib.mkOption {
      type = lib.types.ints.positive;
      default = 1024 * 1024 * 1024;
      description = "Maximum persistent outbound buffer size in bytes.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = !config.nixfleet.roles.opensearch.server.enable;
      message = "The OpenSearch server collects its own journal; enable only one OpenSearch role per host.";
    }];

    services.vector = {
      enable = true;
      package = loggingPkgs.vector;
      journaldAccess = true;
      settings = {
        data_dir = "/var/lib/vector";
        sources.journal = import ./files/journal.nix { pkgs = loggingPkgs; };
        sinks.aggregator = {
          type = "vector";
          inputs = [ "journal" ];
          address = "http://${cfg.endpoint}";
          acknowledgements.enabled = true;
          buffer = {
            type = "disk";
            max_size = cfg.bufferBytes;
            when_full = "block";
          };
        };
      };
    };
    services.journald = if lib.versionAtLeast lib.trivial.release "26.11" then {
      settings.Journal.Storage = "persistent";
    } else {
      extraConfig = lib.mkAfter "Storage=persistent";
    };
  };
}
