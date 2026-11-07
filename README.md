# nixfleet

Central NixOS configuration for multiple hosts, using a flake and native NixOS modules.

## Initial scope

The repository imports the existing configuration of `raspi-u5mi` and `raspi-5zhd`. Both hosts use `aarch64-linux` and NixOS 25.05. The `<nixos-unstable>` lookup is replaced with an explicit flake module argument for the existing Atuin system package. System package lists are centralized as described below.

`wy-q1rs` is an additional `x86_64-linux` host installed with NixOS 26.05, GRUB, UEFI and a Disko-managed SSD layout. Its installed baseline has been verified. The host was aligned with `wy-elo2` for user accounts, networking, tools, Atuin, monitoring and system maintenance. Activation and reboot were verified; see [Wyse notes](docs/wy-q1rs.md).

`hosts/wy-elo2` contains the traditional configuration as a reference and now imports the common package module. Elo2 is not yet included in the flake outputs; this repository change does not update its installed configuration.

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

`modules/services/comin.nix` prepares pull-based deployment for Q1RS, including an automatic per-host SSH key bootstrap. Public-key registration in Forgejo is manual initially. Builds are automatic. Activations require confirmation by default; Q1RS explicitly enables automatic activation in its host configuration. Other shared modules, roles and CI will be added in later steps. There is no automatic module discovery or custom host framework.

## Common system packages

Every host's `configuration.nix` imports `../../modules/common/packages.nix`. The common set contains the union of the previous explicit package lists, except Atuin, whose source remains host-specific. The 62 common packages are resolved from each host's own pinned Nixpkgs input. The module installs packages only; it does not enable services or select the firewall backend.

Hosts can add packages normally; NixOS merges the lists:

```nix
environment.systemPackages = [ pkgs.hello ];
```

Hosts can exclude individual packages from the common set:

```nix
nixfleet.packages.exclude = [ pkgs.vim ];
environment.systemPackages = [ pkgs.neovim ];
```

Exclusions apply only to this common set. Packages added by other modules or NixOS defaults remain independent. A replacement can exclude the common package and add another version, for example `nixfleet.packages.exclude = [ pkgs.git ];` with `environment.systemPackages = [ unstable.git ];` when the host receives the `unstable` argument. No `mkForce` is needed.

Atuin remains an explicit unstable package on the Pis. On the Wyse hosts, `programs.atuin` supplies the package, including Q1RS's existing unstable override. Their shell integration and daemon settings remain unchanged. `mlocate` is now included everywhere as part of the union; the existing `services.locate` configuration still manages its own package and database job.

## Preserved behavior

Boot settings, filesystems, users, networking, existing package selections and service settings are preserved. The common package set adds `iw` to hosts that did not list it and `mlocate` to the Wyse hosts. In particular:

- `raspi-5zhd` still has automatic upgrades with reboot permission and automatic
  garbage collection enabled; `raspi-u5mi` has both automatic mechanisms disabled.
- The system package uses unstable Atuin, while Bash integration explicitly uses
  Atuin from the NixOS 25.05 package set. This existing distinction is intentional
  for the initial import and should be reviewed separately.
- Wi-Fi credentials remain in `/etc/wireless-secrets.conf` outside this repository.

The imported source files have not yet been proven to reproduce the running system closures. External firmware settings and runtime state are not captured by these Nix files.

See [deployment notes](docs/deployment.md) and [Raspberry Pi notes](docs/raspberry-pi-5.md) before activating a configuration. For the new host, see [Wyse notes](docs/wy-q1rs.md).
