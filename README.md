# nixfleet

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

GitOps configuration management for NixOS hosts using a central Git repository, a Nix flake and native NixOS modules. Hosts build and activate configurations through comin's pull-based deployment. The fleet supports `x86_64-linux` and `aarch64-linux`, per-host Nixpkgs inputs, shared defaults and independent boot and network profiles.

<!-- TOC -->

- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Adopt an installed NixOS system](#adopt-an-installed-nixos-system)
    - [Record and back up the installed configuration](#record-and-back-up-the-installed-configuration)
    - [Create the host from the template](#create-the-host-from-the-template)
    - [Register and publish the host](#register-and-publish-the-host)
    - [Transfer the committed source to the target](#transfer-the-committed-source-to-the-target)
    - [Build and test on the target](#build-and-test-on-the-target)
    - [Register the deploy key](#register-the-deploy-key)
    - [Make the bootstrap persistent and hand over to comin](#make-the-bootstrap-persistent-and-hand-over-to-comin)
    - [Verify boot and choose the operating policy](#verify-boot-and-choose-the-operating-policy)
    - [Cleanup target](#cleanup-target)
- [Shared configuration and overrides](#shared-configuration-and-overrides)
- [Deployment and recovery](#deployment-and-recovery)
- [Validation commands](#validation-commands)
- [Further documentation](#further-documentation)

<!-- /TOC -->

## Architecture

`mkHost` creates each explicitly registered NixOS configuration. Its `hostname` parameter selects `hosts/<hostname>/default.nix` and supplies the system hostname. `system` selects the platform, `mainUser` selects the shared administrator account, and the optional `nixpkgs` parameter selects a different Nixpkgs input. The function passes module dependencies through `specialArgs`; each module owns its configuration, upstream imports and package selection.

Shared modules implement operating-system features and services. Site files supply shared infrastructure parameters and operating policy. Boot and network profiles supply reusable defaults for hardware or interface families. Host files select profiles and provide exceptions through the normal NixOS module merge rules. The shared user module creates the primary user, its group and wheel membership. `site/common/users.nix` supplies the administrator SSH key. Services include comin, OpenSSH, resolved, locate, Atuin and collectd.

Optional roles compose several native services behind one host-facing interface. The [OpenSearch role directory](modules/roles/opensearch/README.md) owns its implementation, assets, package override and tests. Hosts enable the server or client role; the flake imports the role definitions and registers the generic check. One checkout manages exactly one site. The [role convention](docs/module-options.md#roles-and-site-defaults) separates parameterized implementation under `modules/`, shared data-center values under [`site/`](site/README.md) and host-specific activation or overrides. The flake imports `site/site-defaults.nix` once; that entry point groups policy under `common/`, `services/` and `roles/`. The convention applies to all modules.

Flake inputs are pinned in `flake.lock`. Commit the lock file with configuration changes and update release inputs. Keep each system's `system.stateVersion` at its installation compatibility value when changing Nixpkgs versions.

## Repository layout

```text
flake.nix                       # Inputs, shared module assembly and host registry
flake.lock                      # Pinned input revisions
site/
  site-defaults.nix             # Central entry point for this checkout's one site
  common/                       # DNS, access, regional and operating policy
  services/                     # Service parameters and baseline activation
  roles/<role>.nix              # Shared parameters for optional roles
hosts/<hostname>/
  default.nix                   # Host entry point
  configuration.nix             # Host configuration and imports
  boot.nix                      # Boot profile, hardware import and exceptions
  hardware-configuration.nix    # Machine-specific hardware and filesystems
  network.nix                   # Network profile and interface exceptions
  firewall.nix                  # Optional host firewall policy
modules/
  common/                       # Users, packages, Nix, locale and firewall
  boot/                         # Shared boot defaults and hardware profiles
  network/                      # Shared network defaults and interface profiles
  services/                     # Service configuration and reboot management
  roles/                        # Optional composed services with local assets and tests
docs/                           # Option reference and operating procedures
tests/                          # Isolated comin reboot tests
Justfile                        # Evaluation, inspection and check commands
```

The [Example Host](hosts/example/README.md) provides this structure with commented overrides. It is a template outside the deployable host registry. Its hardware configuration is a placeholder to replace before use. A host can add storage modules or other files as needed.

## Adopt an installed NixOS system

These steps enroll an existing installation. Work in the central checkout on your development machine; run activation commands on the target host. Replace `<hostname>`, `<username>` and `<address>` with the target's values.

### 1. Record and back up the installed configuration

On the target, save `/etc/nixos` and identify the current NixOS release, `system.stateVersion`, hardware configuration, filesystem mounts, bootloader, kernel, network interfaces and administrator access. Carry over any additional configuration files used by the installation. Keep passwords, private keys and wireless secrets outside Git.

```sh
sudo cp -a /etc/nixos "/root/nixos-before-nixfleet-$(date +%Y%m%d-%H%M%S)"
nixos-version
findmnt /
findmnt /boot
ip -br address
```

Keep the running system's access and boot configuration available while preparing the fleet configuration. Its state version must come from the installed configuration, rather than from the template.

### 2. Create the host from the template

In the development checkout:

```sh
fleet_hostname='<hostname>'
cp -R hosts/example "hosts/$fleet_hostname"
```

Replace the copied `hardware-configuration.nix` with the target's actual file and carry over its storage definitions. Select one boot profile in `boot.nix` and one network profile in `network.nix`; profile selection is independent. Adjust interfaces, addresses, kernel settings and device-specific requirements. Preserve the installed bootloader for the first enrollment; a bootloader migration is a separate procedure. When retaining GRUB, disable the shared `boot.loader.systemd-boot.enable` default and carry over the installed GRUB configuration into `boot.nix`. See [boot profiles](docs/boot.md) and [network profiles](docs/network.md).

Set `system.stateVersion` to the installed value and review the shared defaults, including administrator SSH keys, sudo, firewall ports and services. Preserve required users, access settings and local services through host overrides. Use the copied [configuration examples](hosts/example/configuration.nix) and [firewall examples](hosts/example/firewall.nix).

For controlled enrollment, enable these assignments in the copied `default.nix`:

```nix
nixfleet.services.comin.deployConfirmer.mode = "manual";
nixfleet.services.comin.reboot.enable = false;
```

### 3. Register and publish the host

Add an entry under `nixosConfigurations` in `flake.nix`. Replace the placeholders in this template; use `x86_64-linux` or `aarch64-linux` for `<platform>`:

```nix
"<hostname>" = mkHost {
  hostname = "<hostname>";
  system = "<platform>";
  mainUser = "<username>";
};
```

Keep the output name and `hostname` identical. Choose `mainUser` to match the administrator account you intend to use. Note that the root user should not be used as `mainUser` for security reasons. This concept encourages a regular user and the use of `sudo` instead.

Select a compatible Nixpkgs input; declare and pin an additional input if the installed release requires one. The [Example Host guide](hosts/example/README.md) explains profile and input selection.

Run `just eval`, inspect the changes, then commit and push the complete configuration to `main`, including new files and any lock-file change. The Git remote, trusted SSH server key and shared administrator public key must match the fleet's configuration in `site/services/comin.nix` and `site/common/users.nix`.

### 4. Transfer the committed source to the target

The first activation uses a source copy so the target does not need a working comin deploy key yet. From the development checkout, export the published commit and transfer it:

```sh
git archive --format=tar.gz --output=/tmp/nixfleet-bootstrap.tar.gz HEAD
scp /tmp/nixfleet-bootstrap.tar.gz '<username>@<address>:'
```

On the target, extract it into a new directory:

```sh
mkdir ~/nixfleet-bootstrap
tar -xzf ~/nixfleet-bootstrap.tar.gz -C ~/nixfleet-bootstrap
fleet_hostname=$(hostname -s);echo $fleet_hostname
```

### 5. Build and test on the target

Building on the target supplies the matching Linux platform; a configured remote builder can also perform the build.

```sh
cd nixfleet-bootstrap/
sudo nixos-rebuild build --flake "path:$PWD#$fleet_hostname"
sudo nixos-rebuild test --flake "path:$PWD#$fleet_hostname"
```

The *test* activation changes the running system while leaving the boot default unchanged.

Check network addressing, routing, DNS, required services and a second SSH connection using the intended account before proceeding.

```sh
systemctl --failed
sudo systemctl status comin-ssh-key comin --full --no-pager
```

The key bootstrap runs during activation and generates a stable per-host SSH key. Git authentication will fail until its public key is registered in the next step.

```sh
$ sudo systemctl status comin-ssh-key comin --full --no-pager
...
Nov 08 09:26:09 <hostname> comin[95930]: time="2026-11-08T09:26:09+01:00" level=error msg="Pull from remote 'origin' failed: ssh: handshake failed: ssh: disconnect, reason 2: Too many authentication failures"
...
```

### 6. Register the deploy key

On the target:

```sh
sudo cat /var/lib/comin/ssh/id_ed25519.pub
```

Register this public key as a read-only deploy key on the fleet repository in the git server. Keep the private key on the host. The host does not need the git server API token. See [deploy-key bootstrap](docs/deployment.md#automatic-deploy-key-bootstrap).

### 7. Make the bootstrap persistent and hand over to comin

Validate that comin now connects and pulls from the git server.

```sh
$ sudo systemctl status comin-ssh-key comin --full --no-pager
...
Nov 08 09:27:10 <hostname> comin[95930]: time="2026-11-08T09:27:10+01:00" level=info msg="New commits have been fetched from 'ssh://git@git.example.org/nix/nixfleet.git'"
...
Nov 08 09:27:41 <hostname> comin[95930]: time="2026-11-08T09:27:41+01:00" level=info msg="confirmer: generation 05358feb-9460-4457-bdfa-2becdfbc02a8 has been submitted"
...
```

After validating the test activation, use the same source directory on the target:

```sh
sudo nixos-rebuild switch --flake "path:$PWD#$fleet_hostname"
sudo comin fetch
sudo comin status
```

Wait until comin has built the intended published commit. Inspect its commit ID and the pending confirmation:

```sh
sudo comin status
sudo comin confirmation show
```

Once the intended deployment is awaiting confirmation, accept it:

```sh
sudo journalctl -fu comin &
sudo comin confirmation accept
# observe the process, then kill the tail
# ...
# Nov 08 09:32:12 <hostname> comin[95930]: time="2026-11-08T09:32:12+01:00" level=info msg="store: adding to the list 'deployments successful' the deployment 2f028627-f3df-4211-b6c8-050abfcc2c95"
kill %%
```

Use `sudo comin status` to verify that the Deployer reports success for that commit. A successful build alone does not mean it has been activated. Comin maintains its own system profile and deployment history; the bootstrap source directory is not its managed checkout.

### 8. Verify boot and choose the operating policy

Reboot, then check access, required services and `sudo comin status`. Keep the installation backup until this verification succeeds. Subsequent configuration changes are committed and pushed from the development checkout.

Choose the host's ongoing confirmation and reboot policy using the examples in [default.nix](hosts/example/default.nix). Remove the enrollment-specific `mode = "manual"` override to adopt the shared `"without"` default. To enable the shared automatic reboot behavior after enrollment, remove the explicit `reboot.enable = false` override or set it to `true`. Confirmation-policy changes must still be accepted under the currently active policy. See [deployment](docs/deployment.md) and [reboot management](docs/reboots.md).

### 9. Cleanup target

After verifying a successful comin deployment, move the old installation files out of `/etc/nixos` so they cannot be mistaken for the active configuration. The shared comin module manages `/etc/nixos/README` through Nix and takes the repository address from the configured remote. Keep that notice in place; the one-time cleanup below moves every other entry, including hidden files, into a backup directory:

```sh
sudo bash -euc '
  backup=$(mktemp -d /root/nixos-before-gitops-XXXX)
  find /etc/nixos -mindepth 1 -maxdepth 1 ! -name README -exec mv -t "$backup" -- {} +
  printf "Old configuration saved in %s\n" "$backup"
'
```

Cleanup is deliberately not part of activation: deployments maintain the notice but never automatically delete or move local files. Keep the backup until the system and recovery procedures have been verified.

## Shared configuration and overrides

Fleet options follow `nixfleet.<directory>.<module>.<setting>`. Selected upstream options are aliases with their native names and types; fleet-specific features have their own options. Other NixOS options remain available through their native paths. See the [option reference](docs/options.md) and [module conventions](docs/module-options.md).

Scalar defaults can be overridden in host files. Lists such as extra packages and kernel parameters normally merge; dedicated controls replace only the shared fleet contribution where appropriate:

```nix
nixfleet.common.timeZone = "UTC";
nixfleet.common.nix.gc.dates = "05:30";
nixfleet.common.packages.exclude = [ pkgs.vim ];
environment.systemPackages = [ pkgs.neovim ];
nixfleet.services.openssh.settings.X11Forwarding = false;
```

Common policy includes Nix command and flake support, automatic garbage collection, locale and sudo settings. Boot profiles configure UEFI, kernel and loader defaults. Network profiles configure interfaces, DHCP, IPv6 and wireless settings. Firewall policy is separate and uses nftables by default on every host; service-owned port openings stay with their service modules. Atuin supplies shell history integration; collectd supplies monitoring with explicit network-online dependencies. The [Example Host](hosts/example/README.md) groups overrides by responsibility.

Shared shell configuration exposes `nixfleet.common.shell.shellAliases` and initialization hooks for host and service contributions. Alias keys merge, individual defaults can be overridden or disabled, and services own their related shortcuts. See [shell configuration](docs/shell.md) and the Example Host for aliases and shell functions.

## Deployment and recovery

Every registered host runs comin. The `main` branch deploys with `switch`; `testing-<hostname>` uses `test` to activate without changing the boot default. Deployments proceed without confirmation by default; hosts can select manual or delayed automatic confirmation. Automatic reboot management can run an immediate eligibility check after deployment or defer it to a configured calendar time. Deployment retention and Nix garbage collection manage different parts of the system lifecycle.

Protect deployment branches and review configuration changes before publishing. To inspect a host or trigger a fetch:

```sh
sudo comin status
sudo comin fetch
sudo journalctl -fu comin
```

For local maintenance, pause comin and verify that no deployment is still running. Export a known revision from its bare repository at `/var/lib/comin/repository` into a separate working directory. Retained system generations support recovery when rebuilding is unavailable. Reconcile local changes with Git before returning to normal deployment. See the [emergency procedure](docs/deployment.md#local-emergency-changes-without-git).

## Validation commands

Run these from the repository root. `just` lists the available recipes.

| Command | Purpose |
| --- | --- |
| `just status [revision]` | Show each host's deployment progress towards the selected commit (default: local `HEAD`) over SSH. |
| `just exec '<command>' [hosts...]` | Run a shell command in parallel over SSH on all flake hosts or selected hostnames, with host-prefixed output. |
| `just fetch [hosts...]` | Run `sudo -n comin fetch` through `just exec` on all flake hosts or selected hostnames. |
| `just update` | Update stable and unstable Nixpkgs inputs and evaluate all hosts; leave the separate Pi system input pinned. |
| `just diff '<hostname>'` | Build the local configuration on the host over SSH and compare its packages with the running system, without activation. |
| `just diff-lock` | Preview the stable and unstable input updates as a lockfile diff without changing `flake.lock`. |
| `just eval` | Evaluate all configured platforms and hosts without builds or test execution. |
| `just check` | Evaluate the flake and run checks on the local platform; successful checks can be cached. |
| `just test` | Rerun the reboot and fleet status tests and ShellCheck, with visible logs. |
| `just config '<hostname>' '<configtree>'` | Inspect an evaluated configuration subtree as JSON. |

Local tooling requires Nix and Just; configuration inspection also requires jq, and the fleet status command requires Python 3. Nix provides check dependencies from the pinned input. Comin deployments do not automatically execute these checks; run them before publishing changes. See [validation details](docs/deployment.md#validation-commands).

## Further documentation

- [Example Host](hosts/example/README.md): Host template, profile selection, hardware placeholders and commented override examples.
- [Option reference](docs/options.md): Public fleet options, types, defaults and configuration examples.
- [Module conventions](docs/module-options.md): Module responsibilities, option namespaces, aliases and NixOS merge behavior.
- [Shell configuration](docs/shell.md): Shared aliases, initialization hooks, shell functions and contributions from hosts or services.
- [Deployment](docs/deployment.md): Deploy-key bootstrap, Git branches, confirmation, retention and local emergency procedures.
- [Troubleshooting](docs/troubleshooting.md): DNS-blocked fetches, interrupted switches, unavailable comin RPC and deployment-state recovery.
- [Boot profiles](docs/boot.md): Shared UEFI defaults, boot profiles, kernel settings and bootloader installation.
- [Adding additional disks](docs/additional-disks.md): Identify a disk, configure serial-based mounts, initialize it separately with Disko and deploy through comin.
- [Existing storage mount migration](docs/wy-elo2.md): Rename a boot-critical SSD mount without formatting, using a boot-only deployment and verified rollback path.
- [Network and firewall](docs/network.md): Network profiles, interface overrides, firewall policy and DNSSEC exceptions.
- [Secrets](docs/secrets.md): Persistent OpenBao secret files, optional templates, host identity provisioning and WLAN integration.
- [Automatic reboots](docs/reboots.md): Reboot eligibility, immediate or scheduled checks, disabling reboots and tests.
- [Atuin](docs/atuin.md): Shell history integration, package selection, release compatibility and configuration files.
- [Collectd](docs/collectd.md): Monitoring plugins, Prometheus endpoint and systemd network-online dependencies.
- [OpenSearch logging](docs/opensearch.md): Server/client roles, Vector and Syslog ingestion, native HTTPS, OpenBao OIDC setup and Certbot distribution.
- [Raspberry Pi 5](docs/raspberry-pi-5.md): Hardware-specific kernel, firmware, storage and network requirements.
- [Device-specific installation reference](docs/wy-q1rs.md): Storage layout, UEFI boot, serial-console configuration and installation validation.
