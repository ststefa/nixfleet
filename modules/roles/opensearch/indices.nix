{ config, lib, pkgs, ... }:

let
  cfg = config.nixfleet.roles.opensearch.server;
  json = pkgs.formats.json { };
  indices = import ./files/index-definitions.nix { inherit (cfg) retentionDays; };
  policy = json.generate "opensearch-index-policy.json" indices.policy;
  templates = pkgs.linkFarm "opensearch-index-templates" (lib.mapAttrsToList (name: value: {
    name = "${name}.json";
    path = json.generate "logs-${name}.json" value;
  }) indices.templates);
in
{
  config = lib.mkIf cfg.enable {
    # Index and security provisioning share one ordered initialization unit.
    systemd.services.opensearch-config = {
      restartTriggers = lib.mkAfter [ policy templates ];
      environment = {
        INDEX_POLICY = toString policy;
        INDEX_TEMPLATES = toString templates;
      };
    };
  };
}
