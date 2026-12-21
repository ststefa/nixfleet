let
  fleet = builtins.getFlake ("path:" + toString ../.);
  lib = fleet.inputs.nixpkgs.lib;
  hosts = fleet.nixosConfigurations;
  query = builtins.getEnv "NIXFLEET_QUERY";
  arg = builtins.getEnv "NIXFLEET_TARGET";
  selected = hosts.${arg} or (throw "Unknown fleet host: ${arg}");
  cfg = selected.config;
  names = builtins.attrNames;
  entries = lib.mapAttrsToList;
  active = flags: names (lib.filterAttrs (_: enabled: enabled) flags);

  # A role starts at the first enable option. Nested feature switches belong to it.
  roleNodes = path: node:
    if lib.isOption node then {}
    else if lib.isOption (node.enable or null) then { "${lib.concatStringsSep "." path}" = node; }
    else lib.foldl' (a: b: a // b) {} (entries (key: roleNodes (path ++ [ key ])) node);
  roles = builtins.mapAttrs (_: h: roleNodes [] (h.options.nixfleet.roles or {})) hosts;
  roleFlags = builtins.mapAttrs (_: nodes: builtins.mapAttrs (_: node: node.enable.value) nodes) roles;
  # Some integrations (e.g. Comin) keep their enable switch in the native service.
  serviceFlags = builtins.mapAttrs (_: h:
    builtins.mapAttrs (name: _: h.config.nixfleet.services.${name}.enable
      or (h.config.services.${name}.enable or false)) h.options.nixfleet.services
  ) hosts;
  members = flags: key: active (builtins.mapAttrs (_: values: values.${key} or false) flags);
  union = lists: lib.sort builtins.lessThan (lib.unique (lib.concatLists lists));
  allNames = flags: union (map names (builtins.attrValues flags));
  optionsBelow = node:
    if lib.isOption node then [ (lib.showOption node.loc) ]
    else lib.concatMap optionsBelow (builtins.attrValues node);
  matching = lib.filter (nodes: nodes ? ${arg}) (builtins.attrValues roles);
  role = if matching == [] then throw "Unknown role: ${arg}. See 'just roles'."
    else (builtins.head matching).${arg};

  summary = name: h: {
    host = name;
    architecture = h.config.nixpkgs.hostPlatform.system;
    nixos = h.config.system.nixos.release;
    roles = active roleFlags.${name};
  };
  fw = cfg.networking.firewall;
  ports = rule: {
    tcp = lib.sort builtins.lessThan (lib.unique rule.allowedTCPPorts);
    udp = lib.sort builtins.lessThan (lib.unique rule.allowedUDPPorts);
    tcpRanges = lib.unique rule.allowedTCPPortRanges;
    udpRanges = lib.unique rule.allowedUDPPortRanges;
  };
  nativeRule = interface: rule: (ports rule) // {
    name = "native";
    interfaces = lib.optional (interface != "") interface;
    enable = true;
    log = null;
  };
  hasPorts = r: r.tcp ++ r.udp ++ r.tcpRanges ++ r.udpRanges != [];
  path = lib.splitString "." arg;
  compare = name: h:
    let
      # Preserve missing paths across releases, distinct from a configured null.
      found = lib.hasAttrByPath path h.config;
      value = lib.getAttrFromPath path h.config;
    in {
      host = name;
      inherit found;
      value = if !found then null else if lib.isDerivation value then toString value else value;
    };
in
{
  hosts = entries summary hosts;
  host = summary arg selected // {
    kernel = cfg.boot.kernelPackages.kernel.version;
    admin = selected._module.specialArgs.mainUser;
    services = active serviceFlags.${arg};
    confirmation = if cfg.services.comin.enable then cfg.services.comin.deployConfirmer.mode else "disabled";
    reboot = if !cfg.services.comin.enable || !cfg.nixfleet.services.comin.reboot.enable then "disabled"
      else if cfg.nixfleet.services.comin.reboot.at == null then "immediate"
      else cfg.nixfleet.services.comin.reboot.at;
  };
  roles = map (name: { role = name; hosts = members roleFlags name; }) (allNames roleFlags);
  role = {
    role = arg;
    description = role.enable.description;
    hosts = members roleFlags arg;
    declarations = union (map (nodes: map (lib.removePrefix (toString fleet.outPath + "/"))
      nodes.${arg}.enable.declarations) matching);
    options = union (map (nodes: optionsBelow nodes.${arg}) matching);
  };
  services = map (name: { service = name; hosts = members serviceFlags name; }) (allNames serviceFlags);
  compare = entries compare hosts;
  firewall = {
    inherit (fw) enable trustedInterfaces;
    rules = entries (name: rule: ports rule // {
      inherit name;
      inherit (rule) interfaces enable log;
    }) cfg.nixfleet.common.firewall.rules
      ++ lib.filter hasPorts ([ (nativeRule "" fw) ] ++ entries nativeRule fw.interfaces);
  };
  # Only project public metadata. Never force secret templates or read destination files.
  secrets = entries (name: s: { inherit name; inherit (s) destination; })
    cfg.nixfleet.services.secrets.secrets;
  disks = {
    disks = entries (name: d: { inherit name; inherit (d) device; }) (cfg.disko.devices.disk or {});
    mounts = entries (mount: fs: { inherit mount; inherit (fs) device fsType; }) cfg.fileSystems;
  };
  packages = lib.sort builtins.lessThan (lib.unique (map (p: p.name) cfg.environment.systemPackages));
}.${query}
