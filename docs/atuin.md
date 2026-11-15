# Shared Atuin configuration

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

<!-- TOC -->

- [Configuration directory: ATUIN_CONFIG_DIR](#configuration-directory-atuin_config_dir)
- [Disable the integration](#disable-the-integration)
- [Release compatibility](#release-compatibility)

<!-- /TOC -->

`mkHost` imports `modules/services/atuin.nix` for every host. Shared activation, sync, interface and keyboard preferences are defined in `site/services/atuin.nix`. The implementation handles package selection and release-specific shell and daemon integration. The host files no longer contain repeated TOML or shell-integration blocks.

The public interface is `nixfleet.services.atuin` with `enable`, `package`, `enableBashIntegration`, `flags` and `settings`. Field names match the native NixOS Atuin options. Individual settings are overridable defaults, so a host can change one setting without replacing the complete configuration:

```nix
nixfleet.services.atuin.settings.sync_address = "http://atuin.example.org:8888";
nixfleet.services.atuin.settings.filter_mode = "session";
```

## Configuration directory: ATUIN_CONFIG_DIR

The shared module sets `ATUIN_CONFIG_DIR=/etc/atuin` through `environment.sessionVariables` whenever Atuin is enabled. The native NixOS module additionally sets it through `environment.variables` on the Wyse hosts. This is the default for all four fleet hosts, independently of the selected Atuin package.

The variable selects the directory containing `config.toml`. With this value, Atuin reads `/etc/atuin/config.toml` instead of the config file in the user's normal configuration directory. A personal `~/.config/atuin/config.toml` is not automatically merged with that file. The file under `/etc/atuin` is generated from `nixfleet.services.atuin.settings` and managed by NixOS; make persistent changes in the repository rather than editing the generated file.

Users whose Atuin processes inherit this environment receive the same host-wide sync endpoint, search behavior and other settings. This does not create a shared history database or move login tokens and encryption keys into `/etc/atuin`; their paths remain per-user unless explicitly changed by other settings. The variable selects configuration, not a shared data directory.

This is a default, not a restriction on users: a process can override its environment and select another config directory. Atuin also supports environment overrides for individual settings. The upstream [configuration path implementation](https://github.com/atuinsh/atuin/blob/v18.24.2/crates/atuin-common/src/dirs.rs) and [settings loader](https://github.com/atuinsh/atuin/blob/v18.24.2/crates/atuin-client/src/settings.rs) describe that behavior.

Inspect the active shell environment and generated config link on a host:

```sh
printf '%s\n' "$ATUIN_CONFIG_DIR"
readlink -f /etc/atuin/config.toml
```

The expected variable value is `/etc/atuin`; the generated file points into the Nix store. An existing shell or user daemon may still have an older environment after activation. Use a new login session and, where necessary, refresh the user-service environment and restart the Atuin daemon before diagnosing a discrepancy.

## Disable the integration

To disable the fleet integration:

```nix
nixfleet.services.atuin.enable = false;
```

## Release compatibility

The module selects its backend using the host's pinned Nixpkgs release (`lib.trivial.release`), independently of `system.stateVersion`. No release checks are needed in host files.

| Behavior | Nixpkgs before 26.05 (current Pis: 25.05) | Nixpkgs 26.05 and newer (current Wyse hosts) |
| --- | --- | --- |
| Configuration backend | Explicit TOML generation and Bash hook | Native `programs.atuin` module |
| Default CLI package | Existing pinned unstable Atuin | Host's stable Atuin |
| Bash hook package | Host's stable Atuin, preserving the existing Pi setup | Selected CLI package |
| `sync_frequency` | `"0"` | `"1m"` |
| Daemon autostart | Enabled | Disabled; native systemd user socket |
| Daemon sync interval | 30 seconds | 60 seconds |
| Daemon-fuzzy search and score multipliers | Not added | Existing settings retained |

Both Wyse hosts select the existing unstable package in their host configuration:

```nix
nixfleet.services.atuin.package = unstable.atuin;
```

All four hosts select Atuin 18.24.2 from the existing unstable pin. The Pis keep their stable Bash hook; both Wyse hosts use the selected unstable package consistently for CLI, Bash integration and daemon. This does not migrate the Pi integration or update any input pin.

The fleet interface is implemented explicitly rather than as an alias for the entire `programs.atuin` tree: NixOS 25.05 does not provide that module or its options. On newer releases the fleet module forwards its fields to the native module. Native-only options, such as `programs.atuin.daemon.logLevel`, remain available directly on those releases. Do not assign the same setting through both paths with conflicting values.

Inspect effective settings with:

```sh
just config wy-q1rs nixfleet.services.atuin
just config raspi-u5mi nixfleet.services.atuin.settings
```

The sync endpoint remains unchanged. This module does not enable an Atuin server or move any user's history or credentials.
