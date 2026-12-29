# Explore the fleet

Run these commands from a checkout with Nix, Just and Python 3. They read local configuration, including uncommitted changes. Nix may download missing inputs. No host SSH access is required. Use [deployment status](deployment.md#follow-a-deployment) to check which revision is active.

## Find a host or role

The inventory commands provide an overview of registered hosts and roles before you inspect an individual configuration.

```sh
just hosts
just host wy-q1rs
just roles
just role opensearch.server
just services
```

Start with `just hosts` to see architectures, NixOS releases and role assignments. Pick a host to inspect its kernel, administrator, services, approval mode and reboot policy. The kernel is the one selected by the local flake.

`just roles` includes [registered roles](../modules/README.md#develop-a-new-role) even when no host enables them. Inspect a role to find its description, hosts, source and options. `just services` lists integrations under `nixfleet.services` and their enabled hosts. It also checks the native service switch for integrations such as Comin.

## Compare settings

Pass a dot-separated configuration path to `just compare`. Use [option discovery](options.md) to find paths. Prefer a single value or a small JSON-compatible subtree.

```sh
just compare system.nixos.release
just compare boot.kernelPackages.kernel.version
just compare nixfleet.services.comin.reboot.enable
just compare services.openssh.ports
```

A path that exists on only some releases appears as `<missing>` on the others. A configured `null` is a real value. A path missing everywhere produces an error.

## Inspect inputs and resources

Inventory also exposes the selected inputs and host resources, so you can inspect them without logging in to each machine.

- `just inputs` shows direct lockfile inputs. Age counts UTC calendar days since the locked revision's modification date. A fixed revision appears as `pinned`.
- `just firewall wy-q1rs` shows named allowances, native port and range declarations, and trusted interfaces. Check the [live firewall](network.md#firewall-ownership) for custom rules and actual reachability.
- `just secrets wy-q1rs` lists only managed secret names and destination paths. It never reads credentials or contacts OpenBao.
- `just disks wy-elo2` shows configured filesystem mounts, including bind mounts, and any Disko device declarations. Verify physical devices on the host before [storage changes](storage.md#add-a-data-disk).
- `just packages raspi-u5mi` lists package names from `environment.systemPackages`. Dependencies and user profiles are outside this list.

## Use the results in scripts

Append `--json` to any inventory command. These examples select hosts by role and find machines where a setting is absent.

```sh
just hosts --json | jq -r '.[] | select(.roles | index("opensearch.client")) | .host'
just compare nixfleet.services.resolved.dnssec --json | jq -r '.[] | select(.found == false) | .host'
```
