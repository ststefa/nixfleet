# Find and change a setting

Each host exposes two trees through the flake. `options` describes what you can configure. `config` contains the values after NixOS merges the module, site and host definitions. The commands below evaluate the local checkout, including uncommitted changes. Use [deployment status](deployment.md#follow-a-deployment) to check what a machine is running.

## Discover available options

Use [`just hosts`](inventory.md) to find a registered hostname. The host determines the imported modules and NixOS release. For example, these commands narrow the search from the whole fleet namespace to OpenSSH.

```sh
just options wy-q1rs
just options wy-q1rs nixfleet.services
just options wy-q1rs nixfleet.services.openssh
```

The last command lists the declarations in that namespace.

```text
nixfleet.services.openssh.enable
nixfleet.services.openssh.logFirewallConnections
nixfleet.services.openssh.settings
```

Use `just options wy-q1rs | rg -i firewall` to search across modules. To explore native NixOS options, try `just options wy-q1rs services.openssh`. A structured option such as `settings` appears once. Its individual keys belong to the value.

Available options can differ across releases. Compare `just options wy-q1rs nixfleet.services.resolved` with `just options raspi-u5mi nixfleet.services.resolved` to see how the resolver interface varies.

## Trace a setting to its source

The `nixfleet` namespace groups common settings, services and roles. Some paths are aliases for native NixOS options. Others declare behavior that the fleet adds or adapts across releases.

```sh
just option wy-q1rs nixfleet.services.openssh.enable
just option wy-q1rs nixfleet.services.openssh.logFirewallConnections
just option wy-q1rs services.openssh.ports
```

The first command reports `aliasOf` as `services.openssh.enable`. Its native `default` is `false`. The [site policy](../site/services/openssh.nix) enables the service, so `value` is `true`. The second command describes a fleet-specific logging switch. The third inspects a native setting directly.

Follow `declarations` to the module that introduced the option. For an alias to a single option, `targetDeclarations` points to the native declaration that supplies the type, description and default. `definitions` lists files contributing values, including the alias forwarding module. A missing default and an unset value appear as `<no default>` and `<unset>`. The detail and configuration commands use `jq`.

An alias can also expose an entire namespace. For example, `just option wy-q1rs nixfleet.services.resolved.settings` shows the combined value. Run `just options wy-q1rs services.resolved.settings` to discover the underlying declarations and inspect their defaults individually.

## Read the module

In [the OpenSSH module](../modules/services/openssh.nix), follow `lib.mkAliasOptionModule` from the fleet path to the native path. When the module maps over a list, each name in the list creates an alias. Look for `lib.mkOption` or `lib.mkEnableOption` to find options the module declares itself. Follow `config` and `lib.mkIf` to see what the settings control.

```sh
rg 'mkAliasOptionModule|mkOption|mkEnableOption' modules/services/openssh.nix
```

A shared interface can also hide release differences. For example, [Atuin](services.md#atuin-shell-history) declares its own options and selects the implementation for the host's NixOS release.

## Inspect effective values

Use `just config` when you already know the path and only need the resulting value. It also accepts a whole configuration subtree.

```sh
just config wy-q1rs nixfleet.services.openssh.enable
just config wy-q1rs services.openssh.enable
just config wy-q1rs nixfleet.services.openssh
```

The first two commands read the same switch. Use `just compare services.openssh.enable` to check it across hosts. To try an override, change the relevant [host setting](../hosts/example/configuration.nix), repeat the query and run `just eval` before publishing.

## Choose a guide

- [Host and site overrides](module-options.md) explain how defaults and aliases merge.
- [Boot](storage.md#boot-profiles), [network and firewall](network.md) cover hardware profiles and access.
- [Deployment](deployment.md), [reboots](deployment.md#automatic-reboots) and [secrets](secrets.md) cover activation and credentials.
- [Shell](services.md#shell-settings), [Atuin](services.md#atuin-shell-history), [collectd](services.md#monitoring-with-collectd) and [logging](opensearch.md) cover service configuration.
