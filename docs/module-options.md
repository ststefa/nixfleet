# Module layout and option names

<!-- TOC -->

- [Host configuration](#host-configuration)
- [Roles and site defaults](#roles-and-site-defaults)
- [Native options and aliases](#native-options-and-aliases)
- [Where the convention stops](#where-the-convention-stops)

<!-- /TOC -->

For the complete list of currently available options, types, defaults and examples, see the [Nixfleet option reference](options.md). This document explains the naming and alias conventions.

Our public fleet options follow `nixfleet.<directory>.<module>.<setting>`. The path describes which fleet module owns the option. It is a naming convention for our configuration interface, not automatic discovery or inheritance based on filesystem paths.

| Module | Public fleet options |
| --- | --- |
| `modules/common/packages.nix` | `nixfleet.common.packages.include`, `.exclude` |
| `modules/common/shell.nix` | `nixfleet.common.shell.shellAliases`, `.shellInit`, `.interactiveShellInit`, `.loginShellInit` |
| `modules/common/sudo.nix` | `nixfleet.common.sudo.enable`, `.wheelNeedsPassword`, `.extraConfig` |
| `modules/common/regional.nix` | `nixfleet.common.timeZone`, `nixfleet.common.i18n.defaultLocale`, `nixfleet.common.console.font`, `.keyMap`, `.useXkbConfig` |
| `modules/common/nix.nix` | `nixfleet.common.nix.gc.automatic`, `.dates`, `.persistent`, `.options` |
| `modules/network/common.nix` | `nixfleet.common.network.domain`, `.search`, `.useDHCP`, `.useNetworkd`, `.dhcpcd.enable` |
| `modules/common/firewall.nix` | `nixfleet.common.firewall.enable`, `.nftables.enable`, `.allowedTCPPorts`, `.allowedUDPPorts`, `.rules.*` |
| `modules/services/atuin.nix` | `nixfleet.services.atuin.enable`, `.package`, `.enableBashIntegration`, `.flags`, `.settings` |
| `modules/services/collectd.nix` | `nixfleet.services.collectd.enable`, `.buildMinimalPackage`, `.extraConfig`, `.plugins` |
| `modules/services/secrets.nix` | `nixfleet.services.secrets.enable`, `.address`, `.roleIdFile`, `.secretIdFile`, `.interval`, `.secrets` |
| `modules/services/openssh.nix` | `nixfleet.services.openssh.enable`, `.settings.*`, `.logFirewallConnections` |
| `modules/services/locate.nix` | `nixfleet.services.locate.enable` |
| `modules/services/resolved.nix` | `nixfleet.services.resolved.enable`, `.settings.*` on 26.05 or `.dnssec` and `.extraConfig` on 25.05 |
| `modules/services/comin.nix` | `nixfleet.services.comin.deployConfirmer.*` |
| `modules/services/comin-reboot.nix` | `nixfleet.services.comin.reboot.enable`, `nixfleet.services.comin.reboot.at` |

Modules that extend an existing service share its namespace. The `comin-reboot.nix` file therefore belongs under `services.comin.reboot`, even though the implementation is split into a separate file. Prefixes should remain stable when implementation files are reorganized; do not rename a public option solely because a file moved.

An option can expose a value directly, as with `nixfleet.common.timeZone`. The regional module groups timezone, locale and console aliases behind their established option names. Its site policy lives in `site/common/regional.nix`. The sudo and regional modules alias the listed upstream options. Other native options remain available through `security.sudo`, `i18n` and `console`.

`modules/boot/common.nix` supplies shared systemd-boot defaults without adding fleet options and is imported by both boot profiles. Each host imports `modules/boot/standard.nix` or `modules/boot/raspberry.nix` through its `boot.nix`, independently of its network profile. Profile and host overrides use native `boot.*` options. Kernel parameters and initrd lists remain additive; see [boot profiles](boot.md).

`modules/common/nix.nix` enables `nix-command` and `flakes` as an additive native list. Hosts can add experimental features through `nix.settings.experimental-features`. Its four GC aliases expose native field names under `nixfleet.common.nix.gc`. `site/common/nix.nix` enables automatic GC daily at 04:00, with persistence and `--delete-older-than 7d`. All four values are overridable defaults. Persistence catches up missed runs of an enabled GC timer and does not enable GC by itself. The [example host](../hosts/example/README.md) contains commented examples. No aliases are created for the rest of the native `nix.*` namespace.

## Host configuration

Host files use the fleet interface for these controls:

```nix
nixfleet.common.packages.exclude = [ pkgs.age ];
nixfleet.services.comin.deployConfirmer.mode = "without";
nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
```

Additional packages and other native NixOS settings still use their normal upstream names:

```nix
environment.systemPackages = [ pkgs.neovim ];
networking.nftables.enable = true;
```

The shared scalar common settings use `lib.mkDefault`, so a host can override individual values without `mkForce`:

```nix
nixfleet.common.sudo.wheelNeedsPassword = true;
nixfleet.common.timeZone = "UTC";
nixfleet.common.i18n.defaultLocale = "de_DE.UTF-8";
nixfleet.common.console.keyMap = "us";
```

The sudoers text in `nixfleet.common.sudo.extraConfig` is additive instead: NixOS also contributes native sudoers fragments, so a low-priority default string would be discarded by those normal definitions. Our existing timeout fragment uses `lib.mkBefore` to preserve its content and ordering. Host additions to `extraConfig` merge as lines; replacing all sudoers fragments requires the normal NixOS override mechanisms and also affects upstream contributions.

The `hostname`, `mainUser`, `system` and `nixpkgs` arguments of `mkHost` are function parameters. They are not NixOS options and do not belong under `nixfleet.*`. `hostname` selects `hosts/<hostname>/default.nix` and supplies `networking.hostName` centrally; the host output name must match it. The host list remains explicit.

## Roles and site defaults

The separation between reusable implementation, site policy and host assignments applies to every module under `modules/`, including common settings, services, boot and network profiles, and composed roles. Roles compose related services behind an interface under `nixfleet.roles.<role>`. Keep each larger role in its own directory with its supporting files and tests.

One nixfleet checkout manages exactly one site. `site/site-defaults.nix` is the central entry point for shared data-center policy. It explicitly imports files grouped under `site/common/`, `site/services/` and `site/roles/`. A file may group closely related settings, as `site/common/regional.nix` does for timezone, locale and console preferences.

Site files are NixOS modules that assign declared `nixfleet.*` or native NixOS options. They supply infrastructure addresses, DNS names, trust keys, OIDC scopes and groups, shared package selection, and operational policy such as schedules, retention and baseline service activation. The implementation reads parameters through `config`. The flake composes implementation modules, site policy and host files as separate module inputs.

```text
modules/roles/<role>/
  default.nix                   # Neutral implementation entry point
  options.nix                   # Public interface when a separate file helps
  server.nix                    # Implementation split by responsibility
  client.nix
  files/
  tests/
site/
  site-defaults.nix             # Central entry point for this one site
  common/<feature>.nix          # Shared operating-system and network policy
  services/<service>.nix        # Service parameters and baseline activation
  roles/<role>.nix              # Shared parameters for optional roles
hosts/<hostname>/               # Role activation and host-specific overrides
```

Keep technical defaults, such as a standard port, runtime path or buffer size, with the implementation and option declarations. Hardware profiles supply interface and boot behavior. Hosts select profiles, enable optional roles and specify hardware, disks and machine-specific exceptions. Required site-dependent parameters may have no generic default. Importing a service module makes its options available, and activation follows its enable option. The site policy enables the shared baseline services. `site/roles/<role>.nix` supplies their values through normal option assignments, using `lib.mkDefault` for overridable site defaults. The following example belongs in [`site/roles/opensearch.nix`](../site/roles/opensearch.nix).

```nix
{ lib, ... }:

{
  nixfleet.roles.opensearch = {
    client.endpoint = lib.mkDefault "osd.example.org:6000";
    server.oidc.discoveryUrl = lib.mkDefault
      "https://bao.example.org/v1/identity/oidc/provider/opensearch/.well-known/openid-configuration";
  };
}
```

The role's `default.nix` imports only its implementation modules. The flake separately imports the role entry point and `site/site-defaults.nix`; the latter imports `site/roles/<role>.nix`. Host files enable the required role and can override individual parameters with ordinary assignments; the site modules contain no hostname dispatch or per-host exceptions. Optional role activation belongs to hosts. Baseline service activation lives in `site/services/`, including Atuin, Comin and the secret updater. For example, a client host can use the shared endpoint simply by setting `nixfleet.roles.opensearch.client.enable = true;`.

Normal NixOS merge rules apply. A normal host assignment replaces a `lib.mkDefault` list, while definitions at the same priority merge. Administrator SSH keys use additive ordinary definitions so host-specific keys are retained alongside the site key. Sudoers text uses `lib.mkBefore`. The legacy Atuin integration uses `lib.mkBefore` to preserve its position before other Bash initialization. Document these exceptions alongside the policy. Keep secret contents outside these files and the Nix store; only runtime secret references belong in configuration.

The technical modules must remain usable with another site's parameter values. Reuse in another environment therefore means composing those modules with that environment's own defaults, without editing the service implementation. Generic tests should provide their required site values explicitly through test fixtures. Splitting a role into several files must preserve its public option names and behavior.

## Native options and aliases

Modules implement their features by assigning native NixOS options such as `users.users`, `services.comin`, `systemd.services` and `networking.firewall`. These upstream names stay unchanged. The shared comin module selects `services.comin.package` from `inputs.comin` for the host platform. The shared network module sets `networking.hostName` from the `hostname` module argument. The flake passes these dependencies through `specialArgs` and assembles the modules.

For an upstream setting that we explicitly expose through the fleet interface, prefer a native `lib.mkAliasOptionModule` instead of recreating its type, defaults and validation. `nixfleet.services.comin.deployConfirmer` aliases the entire upstream `services.comin.deployConfirmer` option. It supports both `mode` and `autoconfirm_duration` with the original comin types and merge behavior:

```nix
imports = [
  (lib.mkAliasOptionModule
    [ "nixfleet" "services" "comin" "deployConfirmer" ]
    [ "services" "comin" "deployConfirmer" ])
];
```

`mkAliasOptionModule` returns a NixOS module, which is why the result belongs in `imports`. Its first list is the public alias path; its second list is the existing upstream option path. Each list contains the attribute-path components: `[ "a" "b" ]` denotes `a.b`. The two paths address one setting rather than independent copies. The upstream module must also be imported so its target option is available. The forwarding behavior comes from the Nixpkgs module library; the repository does not implement a separate forwarding mechanism.

The selected target determines the scope. An alias of a scalar exposes that option; an alias of a submodule exposes its entire subtree. Here that includes both confirmation fields, which can be assigned together:

```nix
nixfleet.services.comin.deployConfirmer = {
  mode = "auto";
  autoconfirm_duration = 60;
};
```

Aliases expose selected upstream settings through `nixfleet.*`; they do not hide or prohibit direct use of the original `services.comin.*` options. Preserve the upstream option names beneath the fleet namespace rather than inventing alternative names for the same settings.

For text options, ordering needs special care: a lines alias processes `mkBefore` and `mkAfter` while merging its own definitions, then forwards the merged value without those ordering annotations. Override priorities such as `mkDefault` are preserved, but ordering relative to definitions at the native path is not. Assign order-sensitive fragments directly at the native path. The collectd module does this for its FQDN override, which must follow the native short hostname; see [collectd configuration](collectd.md).

Override priorities are preserved through the alias. The site policy supplies `nixfleet.services.comin.deployConfirmer.mode = lib.mkDefault "without";`. A host's normal assignment `nixfleet.services.comin.deployConfirmer.mode = "manual";` therefore makes the effective `services.comin.deployConfirmer.mode` equal to `"manual"`, without requiring `mkForce`. Conflicting definitions at equal priority remain conflicts under the normal NixOS merge rules; using the native path alongside its alias does not avoid them.

Do not mirror the complete upstream option tree automatically. Add aliases only for upstream settings that are parts of our fleet interface. Fleet-specific features such as scheduled reboots remain real options with their own implementation.

The OpenSSH module exposes the complete native `settings` subtree. `site/services/openssh.nix` supplies the access policy for `X11Forwarding` and `PermitRootLogin` and enables SSH rule logging through `logFirewallConnections`. This fleet option contributes the `ssh` rule to the common generator in `modules/common/firewall-rules.nix`. Site, service, role and host modules contribute through the same named-rule interface. The resolved module exposes native `settings` on 26.05 and native `dnssec` and `extraConfig` on the pinned 25.05 hosts. `site/services/resolved.nix` assigns the corresponding DNSSEC policy. Both network profiles import `modules/network/common.nix` for aliases and technical defaults. `site/common/network.nix` supplies the native per-network submodule default for `networkConfig.DNSSECNegativeTrustAnchors` on both releases. Generated DHCP networks inherit the default as well. The existing `nixfleet.common.network.*` aliases keep their public names despite the implementation move. Service options outside these selected controls retain their original native paths. See the [service option reference](options.md#openssh-locate-and-resolved).

Network profiles under `modules/network/` have no separate options or selection mechanism: each host imports `standard.nix` or `raspberry.nix` explicitly. Profile overrides use native interface options. Common port lists are real options contributing to `rules.common_tcp` and `rules.common_udp`. Named port rules generate their accept and logging statements centrally through the native `extraInputRules` interface. See [network profiles and firewall policy](network.md).

The shared Atuin interface is another exception: NixOS 25.05 has no native `programs.atuin` options to alias. `modules/services/atuin.nix` defines the same fleet fields for both releases and encapsulates the version-dependent implementation. It keeps upstream field names and forwards them to `programs.atuin` from Nixpkgs 26.05 onward. See [Atuin configuration](atuin.md).

## Where the convention stops

The scheme can be applied consistently to our own public options, but a complete one-to-one mapping between every option and a file would be misleading:

- A role may configure several services, packages and firewall rules. Give it an option under `nixfleet.roles.<role>` if it needs one; its implementation still assigns the original upstream options.
- A common module may configure users, SSH and sudo together. A single logical feature can own several native settings without renaming those settings.
- Hardware modules and third-party modules already have their own option namespaces. Configure those directly unless a specific fleet policy needs an additional interface.
- Multiple modules can contribute to one native option, such as a package list or firewall ports. That option has no single owning file in this repository.
- A module may need no public options at all. `modules/common/users.nix` consumes `mainUser` from `mkHost`; inventing an extra option merely to match its filename would add no useful control.

New fleet options should follow this convention. Native NixOS options, third-party option names and flake/function arguments remain available in their original form. This keeps host controls predictable without introducing a second copy of the NixOS API.
