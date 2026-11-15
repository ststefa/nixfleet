{ config, lib, options, ... }:

let
  cfg = config.nixfleet.common.firewall;
  firewall = config.networking.firewall;
  protocols = [ "TCP" "UDP" ];
  activeRules = lib.mapAttrsToList (name: rule: rule // { inherit name; })
    (lib.filterAttrs (_: rule: rule.enable) cfg.rules);

  # Merge intervals before rendering sets and checking port ownership.
  portIntervals = rule: protocol:
    lib.foldl' (merged: next:
      if merged == [ ] then [ next ] else
      let previous = lib.last merged;
      in if next.from <= previous.to + 1 then
        lib.init merged ++ [{ from = previous.from; to = lib.max previous.to next.to; }]
      else merged ++ [ next ]
    ) [ ] (lib.sort (a: b: a.from < b.from)
      (map (port: { from = port; to = port; }) rule."allowed${protocol}Ports"
        ++ rule."allowed${protocol}PortRanges"));
  portsOverlap = left: right: protocol:
    lib.any (a: lib.any (b: a.from <= b.to && b.from <= a.to)
      (portIntervals right protocol)) (portIntervals left protocol);
  interfaceMatches = pattern: name:
    builtins.match (lib.replaceStrings [ "\\*" "\\?" ] [ ".*" "." ]
      (lib.escapeRegex pattern)) name != null;
  scopesOverlap = left: right:
    left.interfaces == [ ] || right.interfaces == [ ] || lib.any
      (name: lib.any (pattern: interfaceMatches pattern name) right.interfaces)
      left.interfaces;

  nativePermissions = [ (firewall // { interfaces = [ ]; }) ]
    ++ lib.mapAttrsToList (name: permission: permission // { interfaces = [ name ]; })
      firewall.interfaces;
  nativeConflicts = rule: lib.filter (protocol:
    lib.any (permission: scopesOverlap rule permission && portsOverlap rule permission protocol)
      nativePermissions
  ) protocols;
  rulePairs = lib.concatMap (left:
    map (right: { inherit left right; })
      (lib.filter (right: builtins.lessThan left.name right.name) activeRules)
  ) activeRules;

  renderRule = rule: protocol:
    let
      intervals = portIntervals rule protocol;
      ports = lib.concatMapStringsSep ", " (range:
        if range.from == range.to then toString range.from
        else "${toString range.from}-${toString range.to}"
      ) intervals;
      interfaceMatch = lib.optionalString (rule.interfaces != [ ])
        "iifname { ${lib.concatMapStringsSep ", " builtins.toJSON (lib.unique rule.interfaces)} } ";
      logging = lib.optionalString rule.log
        ''log prefix "CHAIN=I ACTION=allow RULE=${rule.name} " '';
    in lib.optionalString (intervals != [ ])
      "${interfaceMatch}${lib.toLower protocol} dport { ${ports} } counter ${logging}accept\n";
  renderedRules = lib.concatMapStrings (rule:
    lib.concatMapStrings (renderRule rule) protocols
  ) activeRules;
in
{
  options.nixfleet.common.firewall = {
    allowedTCPPorts = lib.mkOption {
      type = options.networking.firewall.allowedTCPPorts.type;
      default = [ ];
      description = "Common TCP ports opened by the named common_tcp rule.";
    };
    allowedUDPPorts = lib.mkOption {
      type = options.networking.firewall.allowedUDPPorts.type;
      default = [ ];
      description = "Common UDP ports opened by the named common_udp rule.";
    };
    rules = lib.mkOption {
      default = { };
      description = "Named incoming port allowances. Contributions to the same name merge under normal NixOS module rules.";
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          enable = lib.mkOption { type = lib.types.bool; default = true; description = "Generate this port allowance."; };
          log = lib.mkOption { type = lib.types.bool; default = true; description = "Log matching packets with this rule's name before accepting them."; };
          interfaces = lib.mkOption {
            type = lib.types.listOf (lib.types.strMatching "[A-Za-z0-9_.:@-]{1,15}");
            default = [ ];
            description = "Exact incoming interface names; an empty list applies to all interfaces.";
          };
          allowedTCPPorts = lib.mkOption { type = options.networking.firewall.allowedTCPPorts.type; default = [ ]; description = "Allowed TCP ports."; };
          allowedUDPPorts = lib.mkOption { type = options.networking.firewall.allowedUDPPorts.type; default = [ ]; description = "Allowed UDP ports."; };
          allowedTCPPortRanges = lib.mkOption { type = options.networking.firewall.allowedTCPPortRanges.type; default = [ ]; description = "Allowed inclusive TCP port ranges."; };
          allowedUDPPortRanges = lib.mkOption { type = options.networking.firewall.allowedUDPPortRanges.type; default = [ ]; description = "Allowed inclusive UDP port ranges."; };
        };
      });
    };
  };

  config = lib.mkMerge [
    {
      nixfleet.common.firewall.rules = {
        common_tcp = lib.mkIf (cfg.allowedTCPPorts != [ ]) { allowedTCPPorts = cfg.allowedTCPPorts; };
        common_udp = lib.mkIf (cfg.allowedUDPPorts != [ ]) { allowedUDPPorts = cfg.allowedUDPPorts; };
      };
    }
    (lib.mkIf (firewall.enable && renderedRules != "") {
      networking.nftables.enable = lib.mkDefault true;
      networking.firewall.extraInputRules = renderedRules;
      assertions = [
        {
          assertion = config.networking.nftables.enable && (firewall.backend or "nftables") == "nftables";
          message = "Named firewall rules require the nftables firewall backend.";
        }
      ] ++ lib.concatMap (rule: [
        {
          assertion = builtins.match "[A-Za-z0-9_][A-Za-z0-9_.:-]{0,63}" rule.name != null;
          message = "Firewall rule names must contain 1-64 letters, digits, underscores, dots, colons or hyphens and start with a letter, digit or underscore.";
        }
        {
          assertion = lib.all (protocol: lib.all (range: range.from <= range.to)
            rule."allowed${protocol}PortRanges") protocols;
          message = "Firewall rule ${rule.name} has an inverted port range.";
        }
        {
          assertion = nativeConflicts rule == [ ];
          message = "Firewall rule ${rule.name} would be bypassed by native ${lib.concatStringsSep "/" (nativeConflicts rule)} port allowances. Remove overlapping allowed ports/ranges or disable the service's automatic openFirewall setting.";
        }
      ]) activeRules ++ map (pair: {
        assertion = !scopesOverlap pair.left pair.right
          || !lib.any (portsOverlap pair.left pair.right) protocols;
        message = "Firewall rules ${pair.left.name} and ${pair.right.name} overlap. Merge their ports under one rule name or use disjoint interfaces/ports.";
      }) rulePairs;
    })
  ];
}
