# Nixfleet option reference

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

<!-- TOC -->

- [Common settings](#common-settings)
- [Shell configuration](#shell-configuration)
- [OpenSSH, locate and resolved](#openssh-locate-and-resolved)
- [Atuin](#atuin)
- [Collectd](#collectd)
- [Secrets](#secrets)
- [Comin deployment confirmation](#comin-deployment-confirmation)
- [Comin reboots](#comin-reboots)
- [Inspect effective values](#inspect-effective-values)

<!-- /TOC -->

This reference covers the public settings and aliased configuration subtrees below `nixfleet.*`, including the two fields of the comin confirmation submodule. Values below the open Atuin `settings` and collectd `plugins` trees are configuration data, not separately declared NixOS options. OpenSSH `settings` and resolved `settings` retain the complete native settings subtrees, including their upstream validation and defaults. The tables describe fleet defaults; host overrides and contributions from native modules can change the effective value.

Every host created by `mkHost` receives these modules. Put host overrides in its `default.nix` or `configuration.nix`. Common scalar values and individual Atuin settings are overridable defaults; a normal host assignment is sufficient. Aliases preserve the native NixOS types and merge rules. See [the naming convention and alias explanation](module-options.md).

## Secrets

`nixfleet.services.secrets` renders persistent files from OpenBao KV-v2 secrets. The default template writes the `value` field unchanged; optional templates compose other file formats. Consumers do not depend on the agent or OpenBao. See the [complete options, examples and host enrollment procedure](secrets.md). The agent runs on all nodes, including nodes without declared secrets. The Raspberry profile adds the shared `huuskontor` WLAN secret.

## Common settings

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.common.packages.exclude` | List of packages | `[ ]` | Remove packages from the shared package set only. Other modules can still install them. |
| `nixfleet.common.sudo.enable` | Boolean | `true` | Enable sudo. Alias of `security.sudo.enable`. |
| `nixfleet.common.sudo.wheelNeedsPassword` | Boolean | `false` | Require a password for wheel sudo access when true. Alias of `security.sudo.wheelNeedsPassword`. |
| `nixfleet.common.sudo.extraConfig` | Lines of text | Existing 60-minute authentication timestamp fragment | Add sudoers configuration. Alias of `security.sudo.extraConfig`; native module fragments also contribute to the final value. |
| `nixfleet.common.timeZone` | String without spaces, or null | `"Europe/Berlin"` | Host timezone. Alias of `time.timeZone`. It also affects reboot calendar times without an explicit timezone. |
| `nixfleet.common.i18n.defaultLocale` | String | `"en_GB.UTF-8"` | Default system locale. Alias of `i18n.defaultLocale`. |
| `nixfleet.common.console.font` | String, absolute path, or null | `"Lat2-Terminus16"` | Console font. Alias of `console.font`. |
| `nixfleet.common.console.keyMap` | String or absolute path | `"de"` | Console keyboard map. Alias of `console.keyMap`. |
| `nixfleet.common.console.useXkbConfig` | Boolean | `false` | Derive the console keyboard configuration from XKB when true. Alias of `console.useXkbConfig`. |
| `nixfleet.common.nix.gc.automatic` | Boolean | `true` | Enable automatic Nix garbage collection. Alias of `nix.gc.automatic`. |
| `nixfleet.common.nix.gc.dates` | Calendar string on 25.05; list of calendar strings on 26.05, also accepting a single string | `"04:00"` | Run daily at 04:00 in the host timezone. Alias of `nix.gc.dates`. |
| `nixfleet.common.nix.gc.persistent` | Boolean | `true` | Catch up missed GC timer runs when the timer becomes active again. Alias of `nix.gc.persistent`. |
| `nixfleet.common.nix.gc.options` | String | `"--delete-older-than 7d"` | Arguments passed to `nix-collect-garbage`, including its old-generation cleanup policy. Alias of `nix.gc.options`. |
| `nixfleet.common.network.domain` | Null or hostname string | Fleet domain configured in `modules/network/common.nix` | Alias of `networking.domain`. |
| `nixfleet.common.network.useDHCP` | Boolean | `false` in the standard profile; existing hardware default on the Pis | Alias of `networking.useDHCP`; profile-level behavior is retained. |
| `nixfleet.common.network.useNetworkd` | Boolean | `true` in the Raspberry profile; native default otherwise | Alias of `networking.useNetworkd`. Both profiles use explicit systemd-networkd units. |
| `nixfleet.common.network.dhcpcd.enable` | Boolean | `false` | Alias of `networking.dhcpcd.enable`. |
| `nixfleet.common.firewall.enable` | Boolean | `true` | Alias of `networking.firewall.enable`. |
| `nixfleet.common.firewall.nftables.enable` | Boolean | `true` | Alias of `networking.nftables.enable`; shared backend default for all hosts. |
| `nixfleet.common.firewall.allowedTCPPorts` | List of port numbers | `[ 22 80 443 ]` | Common TCP set, merged into native ports alongside service and host contributions. |
| `nixfleet.common.firewall.allowedUDPPorts` | List of port numbers | `[ ]` | Common UDP set, merged into native ports alongside service and host contributions. |

Examples:

```nix
nixfleet.common.packages.exclude = [ pkgs.age ];
environment.systemPackages = [ pkgs.neovim ];
nixfleet.common.sudo.wheelNeedsPassword = true;
nixfleet.common.timeZone = "UTC";
nixfleet.common.i18n.defaultLocale = "de_DE.UTF-8";
nixfleet.common.console.keyMap = "us";
nixfleet.common.nix.gc = {
  dates = "05:30";
  options = "--delete-older-than 30d";
};
```

The shared sudoers fragment is:

```sudoers
# Keep auth for this many minutes
Defaults timestamp_timeout=60
```

Unlike the scalar defaults, this fragment is an ordinary additive definition with `lib.mkBefore`. A `mkDefault` string would be discarded when native NixOS modules add their own normal-priority sudoers text. Host additions to `extraConfig` merge as lines. Replacing the entire result with `lib.mkForce` also removes native contributions, not just this fragment.

The shared package module defines the package set in [modules/common/packages.nix](../modules/common/packages.nix). Excluding a package does not disable related services or remove packages added elsewhere. Additional native sudo, locale and console options remain available through their original namespaces; the common aliases cover only the fields listed above.

Shared GC applies to all four hosts, enabling automatic GC on U5MI and adding an explicit seven-day policy on the Wyse hosts, which previously passed no extra GC arguments. Setting `nixfleet.common.nix.gc.automatic = false` disables the timer. Comin's deployment retention is a separate policy; GC cannot delete store paths still protected by GC roots. The common Nix module also enables `nix-command` and `flakes` directly under `nix.settings.experimental-features`; hosts can add features through that native list.

## Shell configuration

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.common.shell.shellAliases` | Attribute set of strings, paths or null | `la`, `..` and `...`, plus native and service contributions | Alias of `environment.shellAliases`. Override individual keys; use null to disable an alias. |
| `nixfleet.common.shell.shellInit` | Lines of text | Native contributions | Alias of `environment.shellInit`; portable shell initialization. |
| `nixfleet.common.shell.interactiveShellInit` | Lines of text | Native contributions | Alias of `environment.interactiveShellInit`; interactive-shell functions and setup. |
| `nixfleet.common.shell.loginShellInit` | Lines of text | Native contributions | Alias of `environment.loginShellInit`; login-shell setup. |

Hosts and service modules contribute to the same settings. Common and collectd alias values are per-key defaults; unrelated keys merge, normal host assignments override defaults, and text hooks merge as lines. Collectd contributes `collectd-status` and `collectd-logs` only when enabled. See [shared shell configuration](shell.md) for native integration, ordering and examples.

## OpenSSH, locate and resolved

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.services.openssh.enable` | Boolean | `true` | Enable the SSH server. Alias of `services.openssh.enable`. |
| `nixfleet.services.openssh.settings` | Native OpenSSH settings submodule | `X11Forwarding = true`, `PermitRootLogin = "prohibit-password"`, plus upstream defaults | Configure sshd using native field names and types. Individual fleet fields are overridable defaults. |
| `nixfleet.services.locate.enable` | Boolean | `true` | Enable the locate database update service. Alias of `services.locate.enable`. |
| `nixfleet.services.resolved.enable` | Boolean | `true` | Enable systemd-resolved. Alias of `services.resolved.enable`. |
| `nixfleet.services.resolved.settings` | Native resolved settings subtree, NixOS 26.05 onward | `Resolve.DNSSEC = "allow-downgrade"`, plus upstream defaults | Alias of `services.resolved.settings`; use the native section and field names. |
| `nixfleet.services.resolved.dnssec` | `"true"`, `"allow-downgrade"` or `"false"`, NixOS 25.05 only | `"allow-downgrade"` | Alias of the older `services.resolved.dnssec` option; values are strings. |
| `nixfleet.services.resolved.extraConfig` | Lines of text, NixOS 25.05 only | Empty | Native extra resolver configuration. Interface DNSSEC exceptions belong to networkd. |

The resolved module selects the option interface from the host's pinned Nixpkgs release, independently of `system.stateVersion`. It preserves upstream names rather than inventing a renamed DNSSEC option. On the Wyse hosts, override `nixfleet.services.resolved.settings.Resolve.DNSSEC`; on the pinned Pis, override `nixfleet.services.resolved.dnssec`. Other native service options remain accessible through `services.openssh`, `services.locate` and `services.resolved` without additional aliases. Host-specific SSH authorized keys, serial getty settings and per-link DNS policies remain in their host files.

The [example host](../hosts/example/README.md) contains commented examples; each can be enabled independently:

```nix
nixfleet.services.openssh.settings.X11Forwarding = false;
nixfleet.services.openssh.settings.PermitRootLogin = "no";
nixfleet.services.locate.enable = false;
nixfleet.services.resolved.settings.Resolve.DNSSEC = "no";
```

All three services remain enabled unless overridden. Both network profiles import `modules/network/common.nix`, which supplies the configured internal-zone exception through a native per-network default for `networkConfig.DNSSECNegativeTrustAnchors`. Additional networkd definitions, including generated DHCP networks, inherit the same default. No global negative trust-anchor file is installed. `DNSSECNegativeTrustAnchors` is not a valid global `resolved.conf` setting. See [network profiles and firewall policy](network.md) for ownership, host overrides and interface DNSSEC exceptions. Inspect effective values with `just config wy-q1rs nixfleet.services.openssh` or `just config raspi-u5mi nixfleet.services.resolved`.

## Atuin

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.services.atuin.enable` | Boolean | `true` | Enable the shared Atuin configuration and integration. |
| `nixfleet.services.atuin.package` | Package | Stable `pkgs.atuin` from Nixpkgs 26.05 onward; pinned `unstable.atuin` on older releases | Select the installed Atuin CLI package. Both Wyse hosts currently override this with `unstable.atuin`. |
| `nixfleet.services.atuin.enableBashIntegration` | Boolean | `true` | Enable Atuin's Bash hook. |
| `nixfleet.services.atuin.flags` | List of strings | `[ "--disable-up-arrow" ]` | Flags passed to the shell integration. |
| `nixfleet.services.atuin.settings` | TOML value, normally an attribute set | Shared settings plus release-specific defaults | Generate `/etc/atuin/config.toml`. Individual nested values are overridable defaults. |

Examples:

```nix
nixfleet.services.atuin.package = unstable.atuin;
nixfleet.services.atuin.settings.sync_address = "http://atuin.example.org:8888";
nixfleet.services.atuin.settings.filter_mode = "session";
nixfleet.services.atuin.settings.daemon.sync_frequency = 120;
```

The module encapsulates the release difference: before Nixpkgs 26.05 it generates TOML and the existing Bash hook itself; from 26.05 onward it uses native `programs.atuin`. The pinned Nixpkgs release determines this, not `system.stateVersion`.

Shared settings include the synchronization endpoint configured in `modules/services/atuin.nix`, automatic sync, host filtering, compact display, sync records and keyboard preferences. On the Pis the existing sync frequency is `"0"`, daemon autostart is enabled and the daemon sync interval is 30 seconds. On the Wyse hosts the frequency is `"1m"`, the daemon uses a systemd user socket with a 60-second interval, and daemon-fuzzy search retains its existing score multipliers. The complete settings are in [modules/services/atuin.nix](../modules/services/atuin.nix).

`settings` is an open TOML tree. Atuin determines which keys it understands; Nix does not validate every key against Atuin's configuration schema. It is therefore not possible to list every potential nested key as a finite set of fleet options here. The current defaults and release-specific behavior, including the Pi's preserved stable-package Bash hook and `ATUIN_CONFIG_DIR=/etc/atuin`, are documented in [Atuin configuration](atuin.md).

## Collectd

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.services.collectd.enable` | Boolean | `true` | Enable collectd, its network-online dependencies and the TCP 9103 firewall opening. |
| `nixfleet.services.collectd.buildMinimalPackage` | Boolean | `true` | Build only the configured plugins plus native syslog support. |
| `nixfleet.services.collectd.extraConfig` | Lines of text | Additive `Interval 30` and the host's FQDN, ordered with `lib.mkAfter` | Add collectd configuration to the native generated content. |
| `nixfleet.services.collectd.plugins` | Attribute set of text fragments | Existing ten-plugin monitoring set | Add or override plugin configurations; each shared plugin fragment is a default. |

These four fields alias `services.collectd` options. The effective `extraConfig` includes the native generated configuration, not just our appended fragment. The plugin map is open-ended; plugin names and contents are interpreted by collectd. Removing a shared plugin requires replacing the plugin map using native NixOS override rules, rather than assigning an empty additive map. The Prometheus plugin's default port is 9103; if changing it through its plugin text, adjust the firewall configuration as well. See [collectd configuration and systemd ordering](collectd.md).

## Comin deployment confirmation

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.services.comin.deployConfirmer.mode` | `"manual"`, `"without"` or `"auto"` | `"without"` | Activate after a successful build without confirmation, require manual confirmation, or confirm automatically after a delay. |
| `nixfleet.services.comin.deployConfirmer.autoconfirm_duration` | Signed integer, seconds | `120` | Delay before automatic confirmation when mode is `"auto"`. Inherited from the pinned comin module. |

The entire `nixfleet.services.comin.deployConfirmer` submodule is an alias of `services.comin.deployConfirmer`. Its two currently available fields are listed above; upstream additions could extend this alias when the comin input is updated. This is not an alias of the entire `services.comin` tree.

```nix
nixfleet.services.comin.deployConfirmer = {
  mode = "auto";
  autoconfirm_duration = 60;
};
```

An automatic confirmation delay does not add a health check or change the branch's `switch` or `test` operation. See [deployment behavior](deployment.md).

## Comin reboots

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.services.comin.reboot.enable` | Boolean | `true` | Enable the shared automatic reboot mechanism after successful deployments. |
| `nixfleet.services.comin.reboot.at` | Nonempty string or null | `null` | Systemd `OnCalendar` expression for a scheduled reboot check. Null selects an immediate check after deployment and agent startup. |

To schedule a daily check at 04:00 in the host's timezone:

```nix
nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
```

To disable automatic reboots:

```nix
nixfleet.services.comin.reboot.enable = false;
```

A schedule triggers a check, not an unconditional reboot. Missed calendar times are not caught up after boot. The checker skips paused, failed, running, queued or test deployments and verifies the intended boot profile. A kernel change after a successful `switch`, or an applicable successful `boot` deployment, can cause a reboot. Other boot-time-only changes are not comprehensively detected. See [reboot behavior and tests](reboots.md).

## Inspect effective values

```sh
just config wy-q1rs nixfleet
just config raspi-u5mi nixfleet.common
just config wy-elo2 nixfleet.services.atuin
```

These commands show evaluated values, including host overrides and upstream contributions. For example, sudo `extraConfig` includes native sudoers fragments as well as our timeout. Packages appear as store paths in JSON.

`hostname`, `mainUser`, `system` and `nixpkgs` are `mkHost` function parameters rather than `nixfleet.*` options. `hostname` supplies the native `networking.hostName` and selects `hosts/<hostname>/default.nix`. Native settings such as `networking.firewall.allowedTCPPorts`, `services.comin.retention` and `programs.atuin.daemon.logLevel` keep their upstream names. The fleet namespace is a selected interface, not a replacement for every NixOS option.
