# nixfleet

Nixfleet manages a fleet of NixOS machines from one Git repository. Each host pulls its own configuration, builds it locally and activates it with Comin.

## How the fleet works

**Git defines the desired state.** The [host list](hosts/default.nix) registers each host explicitly; its `host.nix` selects the architecture and NixOS release. The [flake](flake.nix) assembles the configurations and the [lockfile](flake.lock) pins the exact input revisions. A commit describes the whole fleet, even when it changes only one machine.

**Hosts share policy and keep their own hardware settings.** [Site defaults](site/README.md) set policy for this installation. Each [host](hosts/) selects boot and network profiles and overrides defaults where needed.

**Roles make server software reusable.** A [role](modules/README.md) brings together the services and infrastructure a component needs. Hosts opt in and the site supplies shared settings. For example, the site defines the logging endpoint, `wy-q1rs` runs the server and `wy-elo2` forwards its journal.

**Each host deploys independently.** Pushing to `main` makes a revision available to all hosts. Each host can be building, running the new system or still offline. A kernel change normally triggers an automatic [reboot](docs/deployment.md#automatic-reboots) after activation.

**Hosts can run different NixOS releases.** Each host can use the default Nixpkgs input or select a separate revision for compatibility. The [Forgejo workflow](.forgejo/workflows/update-nixpkgs.yaml) updates the shared stable and unstable inputs. For example, the [Raspberry Pi hosts](docs/storage.md#keeping-a-compatible-nixos-release-on-raspberry-pi) stay on NixOS 25.05 while other hosts follow the shared stable input.

**The fleet and its options are discoverable.** The flake exposes the hosts, roles and services in the fleet. Each host’s NixOS release and modules determine which options you can configure.

**Secrets stay outside Git.** Hosts declare which files they need. The [OpenBao agent](docs/secrets.md) keeps local copies up to date so services can start even when OpenBao is unavailable.

## Explore the fleet

These commands read the configuration in your local checkout, so you can use them even when the hosts are offline.

| What do you want to know? | Command |
| --- | --- |
| Which machines belong to the fleet? | `just hosts` |
| How is one machine configured? | `just host wy-q1rs` |
| Which roles are available? | `just roles` |
| Which services are enabled where? | `just services` |
| Which nixfleet options can I configure on this host? | `just options wy-q1rs` |
| Which kernel version is configured for each host? | `just compare boot.kernelPackages.kernel.version` |
| Which incoming ports does the firewall allow? | `just firewall wy-q1rs` |
| How old are the pinned flake inputs? | `just inputs` |

Run `just` to list all commands. See [Fleet inventory](docs/inventory.md) and [Configuration options](docs/options.md) for more examples.

## Concepts

- [Module architecture](modules/README.md) shows how to add a software component, integrate it with shared services and test it independently.
- [Configuration scope](docs/module-options.md) explains how defaults and host overrides combine.
- [Site policy](site/README.md) covers administrator access and package selection. [Firewall policy](docs/network.md#firewall-ownership) explains which services are reachable.
- [From Git commit to running system](docs/lifecycle.md) explains what builds, tests and activation establish, when a reboot matters and how to keep a rollback available.

## Add a machine

[Install from a USB drive](docs/installation.md) to build a new machine directly from the fleet flake. To preserve an existing installation, [migrate the host](hosts/example/README.md). Both paths finish with [Comin and OpenBao setup](docs/installation.md#commission-the-host).

## Make and verify a change

A change starts in the local checkout and reaches hosts only after it has been published. The following steps cover review, validation and rollout.

1. Edit `hosts/<hostname>/` for one machine or `site/` for a fleet-wide change. See [where settings belong](docs/module-options.md).
2. Run `just eval` to evaluate the fleet and `just check` for the local platform checks. Review the diff, commit and push to `main` when ready to deploy.
3. Check the published revision from the repository root.

```sh
git fetch origin
just status origin/main
```

Plain `just status` targets your local `HEAD`, which can lag behind automated updates.

## Operating guides

| Task | Start here |
| --- | --- |
| Check a rollout or roll back | [Deployment and recovery](docs/deployment.md) · [Troubleshooting](docs/troubleshooting.md) |
| Operate the VM host | [Incus](docs/incus.md) |
| Change host settings | [Configuration guide](docs/options.md) · [Network and firewall](docs/network.md) |
| Change boot or storage | [Boot and storage](docs/storage.md) |
| Operate services | [Service and shell configuration](docs/services.md) · [Logging](docs/opensearch.md) · [Secrets](docs/secrets.md) |
