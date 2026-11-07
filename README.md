# nixfleet

Central NixOS configuration for multiple hosts, using a flake and native NixOS modules.

## Initial scope

The repository imports the existing configuration of `raspi-u5mi` and `raspi-5zhd`. Both hosts use `aarch64-linux` and NixOS 25.05. The `<nixos-unstable>` lookup is replaced with an explicit flake module argument for the existing Atuin system package. System package lists are centralized as described below.

`wy-q1rs` is an additional `x86_64-linux` host originally installed with NixOS 26.05, GRUB, UEFI and a Disko-managed SSD layout. Its installed baseline has been verified. The repository now selects systemd-boot; the one-time bootloader migration has not been activated. The host was aligned with `wy-elo2` for user accounts, networking, tools, Atuin, monitoring and system maintenance. Activation and reboot of that earlier alignment were verified; see [Wyse notes](docs/wy-q1rs.md) and [bootloader migration](docs/boot.md).

`wy-elo2` is also included through `mkHost`, using the existing NixOS 26.05 stable input, the shared package and user modules, and comin with manual deployment confirmation. Its eMMC root and boot filesystems, SSD bind mounts and systemd-boot configuration are retained. The repository configuration still requires an initial build, activation and deploy-key registration on Elo2.

| Input | Revision | Purpose |
| --- | --- | --- |
| `nixpkgs` | See `flake.lock` (`nixos-26.05`) | Current stable base for the Wyse |
| `nixpkgs-pi` | `ac62194c3917d5f474c1a844b6fd6da2db95077d` | Existing NixOS 25.05 base |
| `nixpkgs-unstable` | `31ecbaca1bdefa45dffc409f0250bd8039ea0010` | Existing unstable Atuin package |
| `disko` | See `flake.lock` | Wyse disk layout and filesystem definitions |

All inputs are pinned in `flake.lock`. Commit it together with configuration changes. The existing `system.stateVersion = "25.05"` is preserved per host; it is not an upgrade selector. The Wyse uses `"26.05"` for its planned new installation. Upgrade the Wyse's stable release input deliberately when adopting a new release; this does not require updating the Pi inputs or any host's state version.

## Layout

```text
hosts/<hostname>/
  default.nix                 # Host entry point
  configuration.nix           # Imported existing settings
  hardware-configuration.nix  # Original generated hardware configuration
```

The Wyse entry point imports `configuration.nix`, which imports `hardware-configuration.nix` and `disk-config.nix`. Disko generates its filesystem definitions; the manually maintained hardware file retains the tested initrd modules and architecture.

`hosts/example/` is an unregistered template with override examples and a hardware placeholder. Copy it to a real hostname and supply its hardware configuration before adding a `mkHost` entry. See the [example host guide](hosts/example/README.md).

The flake's local `mkHost` function assembles the common modules once and passes `hostname`, `mainUser`, `inputs` and the matching `unstable` package set through `specialArgs`. The shared comin module enables the service and selects its architecture-specific package from `inputs.comin`; the shared network module assigns `networking.hostName` from `hostname`. Each host declares its `hostname`, `system`, `mainUser` and, when needed, a different `nixpkgs` input. `hostname` selects `hosts/<hostname>/default.nix` and sets `networking.hostName`; host files no longer repeat the hostname. Keep the output name and `hostname` identical so host selection and comin's machine name agree. Stable Nixpkgs is the default; both Pis explicitly select `nixpkgs-pi`. Q1RS's `default.nix` imports Disko and holds host-specific overrides.

`modules/services/comin.nix` provides pull-based deployment for all four flake hosts, including an automatic per-host SSH key bootstrap. Public-key registration in Forgejo is manual initially. Builds are automatic. Activations require confirmation by default; Q1RS explicitly enables automatic activation in its host configuration. Other shared modules, roles and CI will be added in later steps. Hosts remain explicitly declared; `mkHost` is a local function around native `nixosSystem`, with no automatic module discovery or additional framework.

Automatic reboots after successful comin deployments are enabled by default. Hosts can configure a calendar time with `nixfleet.services.comin.reboot.at`, or disable them with `nixfleet.services.comin.reboot.enable = false`. See [reboot configuration](docs/reboots.md) for timing, checks and operational commands.

Own public options follow `nixfleet.<directory>.<module>.<setting>`, for example `nixfleet.common.packages.exclude` and `nixfleet.services.comin.deployConfirmer.mode`. Native NixOS option names remain unchanged. See the [complete option reference](docs/options.md) for types, defaults and examples, and [module and option naming](docs/module-options.md) for aliases, ownership and exceptions.

`modules/services/collectd.nix` centralizes monitoring, its TCP 9103 firewall opening and both the `Requires` and `After` dependencies on `network-online.target`. Hosts can override the exposed native settings through `nixfleet.services.collectd.*`. See [collectd and startup ordering](docs/collectd.md).

`modules/services/openssh.nix`, `locate.nix` and `resolved.nix` centralize the other shared services with overridable defaults. OpenSSH enables X11 forwarding and permits root login with keys; locate and resolved remain enabled. Resolved retains DNSSEC `allow-downgrade` using the native API of each host's pinned release. Host-specific SSH keys and serial getty configuration remain local; the global `nom.cx` DNSSEC exception now applies to all hosts. The [example host](hosts/example/README.md) contains commented override examples. See the [service option reference](docs/options.md#openssh-locate-and-resolved).

## Common host defaults

`mkHost` imports the following small modules for every host. Existing values are preserved except for the requested Q1RS bootloader change. Scalar settings use `lib.mkDefault`, so host files can override them through the listed option paths; the existing sudoers timeout is an additive text fragment so upstream sudoers contributions remain intact.

| Module | Existing default | Host override |
| --- | --- | --- |
| `modules/common/boot.nix` | systemd-boot, ten generations, EFI variable writes enabled | Native `boot.loader.*`; Pi exceptions stay host-specific |
| `modules/common/network.nix` | Domain `heldenzeit.net`, networkd enabled, dhcpcd disabled | `nixfleet.common.network.*` and native interface settings |
| `modules/common/firewall.nix` | Firewall enabled, TCP 22/80/443, unchanged per-host backend | `nixfleet.common.firewall.*` and native service/host port additions |
| `modules/common/nix.nix` | Experimental features `nix-command` and `flakes`; automatic GC daily at 04:00, persistent, `--delete-older-than 7d` | `nixfleet.common.nix.gc.*` for GC, native `nix.settings.*` for additional settings |
| `modules/common/sudo.nix` | Enabled, passwordless wheel, authentication timestamp of 60 minutes | `nixfleet.common.sudo.*` |
| `modules/common/timeZone.nix` | `Europe/Berlin` | `nixfleet.common.timeZone` |
| `modules/common/i18n.nix` | `en_GB.UTF-8` | `nixfleet.common.i18n.defaultLocale` |
| `modules/common/console.nix` | `Lat2-Terminus16`, German keymap, no XKB-derived keymap | `nixfleet.common.console.*` |

For example, `nixfleet.common.timeZone = "UTC";` changes only that host's timezone. The fleet options are aliases to native NixOS options; their names and merge behavior are preserved. See [module and option naming](docs/module-options.md). Serial boot parameters and the Q1RS serial getty remain in the host configuration.

The shared boot defaults work for both x86_64 and the existing UEFI-based Raspberry Pi installations. Pi EFI variable writes, timeout and U5MI's generation limit retain their existing values. Q1RS changes from GRUB to systemd-boot and requires a one-time installation step; serial boot-menu access then depends on firmware redirection. See [boot configuration](docs/boot.md).

## Network profiles and firewall

`hosts/<hostname>/network.nix` explicitly imports `modules/network/standard.nix` for the Wyse hosts or `modules/network/raspberry.nix` for the Pis. Shared base settings and firewall policy are separate modules under `common`. Pi WLAN differences remain host-specific. Optional host `firewall.nix` files hold the Pi k3s/flannel openings and Q1RS’s nftables selection. Service-owned ports stay with their services. The global `nom.cx` exception is provided by resolved for all four hosts. See [network profiles and firewall policy](docs/network.md) for defaults, overrides and validation.

## Primary user

`mkHost` requires a `mainUser` name and passes it through `specialArgs` to `modules/common/users.nix`. That shared module defines a normal user, a matching primary group, wheel membership and the existing administrator SSH public key. Host configurations no longer repeat those definitions. Existing names remain `2leo` on Elo2, `rsq1` on Q1RS, `miu5` on U5MI and `hd5z` on 5ZHD; home directories and sudo settings remain unchanged. Root's separate authorized key on Q1RS remains host-specific.

```nix
wy-q1rs = mkHost {
  hostname = "wy-q1rs";
  system = "x86_64-linux";
  mainUser = "rsq1";
};
```

## Common system packages

Every host's `configuration.nix` imports `../../modules/common/packages.nix`. The common set contains the union of the previous explicit package lists, except Atuin, whose source remains host-specific. The 62 common packages are resolved from each host's own pinned Nixpkgs input. The module installs packages only; it does not enable services or select the firewall backend.

Hosts can add packages normally; NixOS merges the lists:

```nix
environment.systemPackages = [ pkgs.hello ];
```

Hosts can exclude individual packages from the common set:

```nix
nixfleet.common.packages.exclude = [ pkgs.vim ];
environment.systemPackages = [ pkgs.neovim ];
```

Exclusions apply only to this common set. Packages added by other modules or NixOS defaults remain independent. A replacement can exclude the common package and add another version, for example `nixfleet.common.packages.exclude = [ pkgs.git ];` with `environment.systemPackages = [ unstable.git ];` when the host receives the `unstable` argument. No `mkForce` is needed.

The shared `modules/services/atuin.nix` module supplies Atuin on all hosts. It encapsulates the Nixpkgs 25.05 compatibility path and the native integration from 26.05 onward. Settings can be overridden through `nixfleet.services.atuin.settings`; Both Wyse hosts select `nixfleet.services.atuin.package = unstable.atuin`. Package versions, shell integration and daemon settings remain unchanged. See [Atuin configuration](docs/atuin.md). `mlocate` is now included everywhere as part of the union; the existing `services.locate` configuration still manages its own package and database job.

## Checks

Use the Justfile from the repository, or run `just` to list its commands:

```sh
just check
just test
just eval
just config wy-q1rs services.comin
```

`config <hostname> <configtree>` shows the effective configuration below `config` as formatted JSON and requires local `jq`. `check` runs `nix flake check`, including the reboot tests and ShellCheck on the local platform. `test` reruns only that isolated check with `--rebuild` and prints its test log, even when a cached result exists. `eval` evaluates all supported platforms without building or running tests. Nix supplies the test dependencies from the pinned stable input. `just check` can reuse successful cached checks; `just test` deliberately reruns them. See [deployment validation](docs/deployment.md#validation-commands) and [reboot tests](docs/reboots.md#local-checks). Comin host builds and Git pushes do not run these checks automatically; no CI pipeline is configured.

## Local emergency changes and unavailable Git

Comin does not prevent local NixOS administration. Git remains the normal source of truth, but local builds and activations are supported as a deliberate emergency procedure when Git or the network is unavailable.

Pause comin first and check that no deployment is still running:

```sh
sudo comin suspend
sudo comin status
```

Export the intended revision from comin's bare Git repository at `/var/lib/comin/repository` into a separate source directory for emergency edits, following the procedure below. That directory is not a working checkout and cannot simply be copied as flake source. Do not edit comin's managed repository or assume an old `/etc/nixos` installation snapshot is current. Initially activate the local configuration with `nixos-rebuild test`; use `switch` only when it should also become the boot default. Offline builds require locally available flake inputs, sources and build dependencies. A retained, already built system generation can be activated without rebuilding or contacting Git.

After recovery, carry the intended change into the central repository, review and push it, inspect any pending deployment, and resume comin. Fetching an unchanged Git commit does not necessarily undo a local activation. A deliberate redeployment may be needed. Normal `nixos-rebuild switch` and comin use different profiles, so avoid leaving both in routine use; old manual generations require separate cleanup.

See the [emergency procedure](docs/deployment.md#local-emergency-changes-without-git) for copy, activation, rollback and return-to-GitOps commands. Pausing or stopping the agent is not a substitute for checking its state again after an agent restart or reboot.

## Preserved behavior

Boot settings are preserved except for the deliberate Q1RS migration from GRUB to systemd-boot described above. Filesystems, users, interface configuration and existing package selections are preserved. The `nom.cx` DNSSEC exception now applies globally to all hosts. All flake hosts now use comin; channel-based automatic upgrades are disabled to avoid competing deployment mechanisms. The common package set adds `iw` to hosts that did not list it and `mlocate` to the Wyse hosts. In particular:

- All four hosts use the shared automatic garbage collection defaults, including U5MI, where it was previously disabled. Both Pis use comin with manual deployment confirmation.
- The system package uses unstable Atuin, while Bash integration explicitly uses
  Atuin from the NixOS 25.05 package set. This existing distinction is intentional
  for the initial import and should be reviewed separately.
- Wi-Fi credentials remain in `/etc/wireless-secrets.conf` outside this repository.

The imported source files have not yet been proven to reproduce the running system closures. External firmware settings and runtime state are not captured by these Nix files.

See [deployment notes](docs/deployment.md) and [Raspberry Pi notes](docs/raspberry-pi-5.md) before activating a configuration. For the new host, see [Wyse notes](docs/wy-q1rs.md).
