{ retentionDays }:
let
  mappings = {
    dynamic = false;
    properties = {
      "@timestamp".type = "date";
      message.type = "text";
      host.properties.name.type = "keyword";
      systemd.properties.unit.type = "keyword";
      process.properties.name.type = "keyword";
      log.properties.syslog.properties.severity.properties.code.type = "integer";
      event.properties = {
        original = { type = "keyword"; index = false; doc_values = false; };
        dataset.type = "keyword";
        category.type = "keyword";
      };
      firewall.properties = {
        "in".type = "keyword";
        out.type = "keyword";
        src.type = "ip";
        dst.type = "ip";
        sport.type = "integer";
        dport.type = "integer";
        proto.type = "keyword";
        action.type = "keyword";
        rule.type = "keyword";
        chain.type = "keyword";
        error.type = "text";
      };
      application.type = "flat_object";
      caddy.properties.vhost.type = "keyword";
      caddy.properties.log_type.type = "keyword";
      caddy.properties.request.properties = {
        client_ip.type = "ip";
        method.type = "keyword";
        uri = { type = "keyword"; ignore_above = 8191; };
        path = { type = "keyword"; ignore_above = 8191; };
        protocol.type = "keyword";
      };
      caddy.properties.response.properties = {
        status.type = "integer";
        size.type = "long";
      };
      caddy.properties.duration.type = "double";
      journal = { type = "object"; enabled = false; };
      error.properties.message.type = "text";
    };
  };
in
{
  policy.policy = {
    description = "Roll logs weekly or at 5 GB, delete after ${toString retentionDays} days.";
    default_state = "hot";
    ism_template = [{ index_patterns = [ "logs-system-*" "logs-firewall-*" ]; priority = 100; }];
    states = [
      {
        name = "hot";
        actions = [{ rollover = { min_index_age = "7d"; min_size = "5gb"; }; }];
        transitions = [{ state_name = "delete"; conditions.min_index_age = "${toString retentionDays}d"; }];
      }
      { name = "delete"; actions = [{ delete = { }; }]; transitions = [ ]; }
    ];
  };
  templates = builtins.listToAttrs (map (category: {
    name = category;
    value = {
      index_patterns = [ "logs-${category}-*" ];
      priority = 100;
      template = {
        settings = {
          number_of_shards = 1;
          number_of_replicas = 0;
          refresh_interval = "5s";
          "plugins.index_state_management.rollover_alias" = "logs-${category}";
        };
        inherit mappings;
      };
    };
  }) [ "system" "firewall" ]);
}
