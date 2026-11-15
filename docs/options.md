# Nixfleet option reference

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Site policy is defined under `site/`, and technical defaults are defined in the linked implementation modules.

<!-- TOC -->

- [Common settings](#common-settings)
- [Shell configuration](#shell-configuration)
- [OpenSSH, locate and resolved](#openssh-locate-and-resolved)
- [Atuin](#atuin)
- [Collectd](#collectd)
- [Secrets](#secrets)
- [OpenSearch roles](#opensearch-roles)
- [Comin deployment confirmation](#comin-deployment-confirmation)
- [Comin reboots](#comin-reboots)
- [Inspect effective values](#inspect-effective-values)

<!-- /TOC -->

This reference covers the public settings and aliased configuration subtrees below `nixfleet.*`, including the two fields of the comin confirmation submodule. Values below the open Atuin `settings` and collectd `plugins` trees are configuration data, not separately declared NixOS options. OpenSSH `settings` and resolved `settings` retain the complete native settings subtrees, including their upstream validation and defaults. The tables describe effective fleet defaults with `site/site-defaults.nix` imported. Standalone modules supply technical defaults and use enable options for service activation. Host overrides and native contributions can change the effective values. See the [site policy inventory](../site/README.md).

Every host created by `mkHost` receives these modules. Put host overrides in its `default.nix` or `configuration.nix`. Common scalar values and individual Atuin settings are overridable defaults; a normal host assignment is sufficient. Aliases preserve the native NixOS types and merge rules. See [the naming convention and alias explanation](module-options.md).

## Secrets

`nixfleet.services.secrets` renders persistent files from OpenBao KV-v2 secrets. The default template writes the `value` field unchanged; optional templates compose other file formats. Consumers do not depend on the agent or OpenBao. See the [complete options, examples and host enrollment procedure](secrets.md). The agent runs on all nodes, including nodes without declared secrets. `site/common/wireless.nix` adds the shared `huuskontor` WLAN secret when wireless is enabled. The standalone secret updater defaults to disabled and requires an OpenBao address when enabled.

## Common settings

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.common.packages.include` | List of packages | Selection in `site/common/packages.nix` | Shared system package set before exclusions. |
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
| `nixfleet.common.network.domain` | Null or hostname string | Fleet domain configured in `site/common/network.nix` | Alias of `networking.domain`. |
| `nixfleet.common.network.useDHCP` | Boolean | `false` in the standard profile; existing hardware default on the Pis | Alias of `networking.useDHCP`; profile-level behavior is retained. |
| `nixfleet.common.network.useNetworkd` | Boolean | `true` in the Raspberry profile; native default otherwise | Alias of `networking.useNetworkd`. Both profiles use explicit systemd-networkd units. |
| `nixfleet.common.network.dhcpcd.enable` | Boolean | `false` | Alias of `networking.dhcpcd.enable`. |
| `nixfleet.common.firewall.enable` | Boolean | `true` | Alias of `networking.firewall.enable`. |
| `nixfleet.common.firewall.nftables.enable` | Boolean | `true` | Alias of `networking.nftables.enable`; shared backend default for all hosts. |
| `nixfleet.common.firewall.allowedTCPPorts` | List of port numbers | `[ ]` | TCP ports opened by `rules.common_tcp`. |
| `nixfleet.common.firewall.allowedUDPPorts` | List of port numbers | `[ ]` | UDP ports opened by `rules.common_udp`. |

The site defines TCP 80 and 443 under `nixfleet.common.firewall.rules.http`. The rule generator is implemented in `modules/common/firewall-rules.nix` and imported by the common firewall module and participating services/roles.

| Rule field under `nixfleet.common.firewall.rules.<name>` | Default | Meaning |
| --- | --- | --- |
| `enable` | `true` | Generate this allowance. |
| `log` | `true` | Log the matched rule and action alongside the accept verdict. |
| `interfaces` | `[ ]` | Exact incoming interface names. An empty list applies to all interfaces. |
| `allowedTCPPorts`, `allowedUDPPorts` | `[ ]` | Allowed ports, using native NixOS list types. |
| `allowedTCPPortRanges`, `allowedUDPPortRanges` | `[ ]` | Inclusive `{ from; to; }` ranges, using native NixOS types. |

Contributions at equal priority merge under the same name. Ports are deduplicated and intervals merged before rendering. Native or differently named overlapping allowances on intersecting interfaces cause an assertion failure. See [named firewall rules](network.md#firewall-ownership) for ownership, merge priorities, service integration and event semantics.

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

The site defines the package set in [site/common/packages.nix](../site/common/packages.nix). `nixfleet.common.packages.include` selects that set, and `.exclude` subtracts packages before it is added to `environment.systemPackages`. Excluding a package does not disable related services or remove packages added elsewhere. Additional native sudo, locale and console options remain available through their original namespaces; the common aliases cover only the fields listed above.

Shared GC applies to all four hosts, enabling automatic GC on U5MI and adding an explicit seven-day policy on the Wyse hosts, which previously passed no extra GC arguments. Setting `nixfleet.common.nix.gc.automatic = false` disables the timer. Comin's deployment retention is a separate policy; GC cannot delete store paths still protected by GC roots. The common Nix module also enables `nix-command` and `flakes` directly under `nix.settings.experimental-features`; hosts can add features through that native list.

## Shell configuration

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.common.shell.shellAliases` | Attribute set of strings, paths or null | Site aliases from `site/common/shell.nix` and `site/services/comin.nix`, plus native contributions | Alias of `environment.shellAliases`. Override individual keys; use null to disable an alias. |
| `nixfleet.common.shell.shellInit` | Lines of text | Native contributions | Alias of `environment.shellInit`; portable shell initialization. |
| `nixfleet.common.shell.interactiveShellInit` | Lines of text | Native contributions | Alias of `environment.interactiveShellInit`; interactive-shell functions and setup. |
| `nixfleet.common.shell.loginShellInit` | Lines of text | Native contributions | Alias of `environment.loginShellInit`; login-shell setup. |

Hosts and service modules contribute to the same settings. Common and collectd alias values are per-key defaults; unrelated keys merge, normal host assignments override defaults, and text hooks merge as lines. Collectd contributes `collectd-status` and `collectd-logs` only when enabled. See [shared shell configuration](shell.md) for native integration, ordering and examples.

## OpenSSH, locate and resolved

| Option | Type | Fleet default | Meaning |
| --- | --- | --- | --- |
| `nixfleet.services.openssh.enable` | Boolean | `true` | Enable the SSH server. Alias of `services.openssh.enable`. |
| `nixfleet.services.openssh.settings` | Native OpenSSH settings submodule | `X11Forwarding = true`, `PermitRootLogin = "prohibit-password"`, plus upstream defaults | Configure sshd using native field names and types. Individual fleet fields are overridable defaults. |
| `nixfleet.services.openssh.logFirewallConnections` | Boolean | `true` from site policy, `false` standalone | Contribute `rules.ssh` using `services.openssh.ports` and disable the native automatic SSH opening. The common generator owns the rule and logging. |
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

These four fields alias `services.collectd` options. The effective `extraConfig` includes the native generated configuration, not just our appended fragment. The plugin map is open-ended; plugin names and contents are interpreted by collectd. Removing a shared plugin requires replacing the plugin map using native NixOS override rules, rather than assigning an empty additive map. The Prometheus plugin's default port is 9103; if changing it through its plugin text, adjust `nixfleet.common.firewall.rules.collectd.allowedTCPPorts` as well. See [collectd configuration and systemd ordering](collectd.md).

## OpenSearch roles

The two roles configure native NixOS services and default to disabled. Assign them in host files. Q1RS enables the server; Elo2 enables the client. The flake only imports the role definitions and registers generic checks, without host-specific logging logic. See [OpenSearch logging](opensearch.md) for OpenBao setup, certificates and operation.

| Option | Default | Meaning |
| --- | --- | --- |
| `nixfleet.roles.opensearch.server.enable` | `false` | Run OpenSearch, Dashboards and the Vector aggregator, including the local journal. |
| `nixfleet.roles.opensearch.server.clusterName` | `nixfleet-logs` from site defaults | OpenSearch cluster name; the generic implementation defaults to `opensearch`. |
| `nixfleet.roles.opensearch.server.dataDir` | `/data/opensearch` | Persistent backend data, with a required mount dependency. |
| `nixfleet.roles.opensearch.server.vectorDataDir` | `/data/vector` | Aggregator buffers and checkpoints. |
| `nixfleet.roles.opensearch.server.heap` | `4g` | Initial and maximum JVM heap. |
| `nixfleet.roles.opensearch.server.retentionDays` | `90` | Index deletion age. |
| `nixfleet.roles.opensearch.server.bufferBytes` | `4294967296` | Persistent buffer capacity per output. |
| `nixfleet.roles.opensearch.server.vectorPort` | `6000` | Plaintext Vector TCP listener. |
| `nixfleet.roles.opensearch.server.syslogPort` | `514` | Plaintext Syslog TCP and UDP listeners. |
| `nixfleet.roles.opensearch.server.dashboards.publicUrl` | `null` | HTTPS origin; null keeps the UI on loopback HTTP port 5601. |
| `nixfleet.roles.opensearch.server.dashboards.certificateFile` | `/var/lib/opensearch-dashboards/tls/fullchain.pem` | Browser-facing PEM certificate chain. |
| `nixfleet.roles.opensearch.server.dashboards.keyFile` | `/var/lib/opensearch-dashboards/tls/privkey.pem` | Browser-facing PEM private key. |
| `nixfleet.roles.opensearch.server.oidc.enable` | `false` | Enable OIDC alongside the local recovery login; requires HTTPS. |
| `nixfleet.roles.opensearch.server.oidc.discoveryUrl` | OpenBao provider `opensearch` | Provider metadata URL. |
| `nixfleet.roles.opensearch.server.oidc.subjectKey` | `"preferred_username"` from site defaults | ID token claim used as the username; the generic default is `"sub"`. |
| `nixfleet.roles.opensearch.server.oidc.scopes` | `[ "openid" "groups" "opensearch" ]` from site defaults | Scopes requested by Dashboards; the generic default is `[ "openid" ]`. |
| `nixfleet.roles.opensearch.server.oidc.groups.{admin,user,guest}` | `osd_admin`, `osd_user`, `osd_guest` from site defaults | Group names mapped to the three access levels when OIDC is enabled. |
| `nixfleet.roles.opensearch.server.oidc.clientIdFile` | `/var/lib/opensearch-dashboards/oidc/client-id` | Runtime file containing the generated OIDC client ID. |
| `nixfleet.roles.opensearch.server.oidc.clientSecretFile` | `/var/lib/opensearch-dashboards/oidc/client-secret` | Runtime file containing its secret. |
| `nixfleet.roles.opensearch.client.enable` | `false` | Forward the local journal through Vector. |
| `nixfleet.roles.opensearch.client.endpoint` | `osd.heldenzeit.net:6000` | Aggregator host:port; the role explicitly selects plaintext HTTP for the Vector protocol. |
| `nixfleet.roles.opensearch.client.bufferBytes` | `1073741824` | Local persistent outbound buffer capacity. |

Site-dependent values are centralized in [`site/roles/opensearch.nix`](../site/roles/opensearch.nix) as overridable option assignments. The standalone implementation requires an endpoint for an enabled client and provider/group parameters for enabled OIDC. Host assignments override site defaults normally.

The server role currently requires NixOS 26.05 or newer on x86_64 Linux. Clients also work on the fleet's older Pi systems using the stable input's Vector and journalctl. Additional native `services.vector.settings` contributions remain available; passwords use the native file secret backend and never enter Nix configuration values.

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
