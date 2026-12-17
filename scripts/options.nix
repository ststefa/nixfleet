let
  hostname = builtins.getEnv "NIXFLEET_HOST";
  path = builtins.getEnv "NIXFLEET_OPTION";

  # Use the working tree, including new modules that have not been staged yet.
  fleet = builtins.getFlake ("path:" + toString ../.);
  lib = fleet.inputs.nixpkgs.lib;
  host = fleet.nixosConfigurations.${hostname} or (throw "Unknown fleet host: ${hostname}");
  lookup = name: lib.attrByPath (lib.splitString "." name)
    (throw "Unknown option or namespace on ${hostname}: ${name}") host.options;
  node = lookup path;

  # Stop at declared options. A submodule or free-form value can itself be an attrset.
  list = tree:
    if lib.isOption tree then [ (lib.showOption tree.loc) ]
    else lib.concatMap list (builtins.attrValues tree);

  # mkAliasOptionModule exposes the destination in the generated description
  # on both supported releases. The destination owns the default.
  alias = builtins.match "Alias of [{]option[}]`([^`]+)`[.]" (node.description or "");
  aliasPath = builtins.head alias;
  target = if alias == null then node else lookup aliasPath;
  # Some aliases (e.g. resolved.settings) forward an entire namespace.
  option = if lib.isOption target then target else node;
  value =
    if !lib.isOption target then lib.getAttrFromPath (lib.splitString "." aliasPath) host.config
    else if target.isDefined then target.value
    else "<unset>";
  display = value:
    if builtins.isFunction value then "<function>"
    else if lib.isDerivation value then toString value
    else if builtins.isList value then map display value
    else if builtins.isAttrs value then builtins.mapAttrs (_: display) value
    else value;
  sources = map (file: lib.removePrefix (toString fleet.outPath + "/") file);
in
{
  options = lib.concatMapStrings (name: name + "\n") (list node);
  option =
    if !lib.isOption node then
      throw "${path} is a namespace. Use 'just options ${hostname} ${path}' to list its options."
    else {
      inherit path;
      type = option.type.description;
      description = option.description or null;
      declarations = sources node.declarations;
      definitions = lib.unique (sources (node.files ++ option.files));
      default = if option ? default then display option.default else "<no default>";
      value = display value;
    } // lib.optionalAttrs (alias != null) {
      aliasOf = aliasPath;
      targetDeclarations = sources (target.declarations or []);
    };
}
