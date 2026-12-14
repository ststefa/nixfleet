# Deployment

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

<!-- TOC -->

- [Sources and current scope](#sources-and-current-scope)
- [Automatic deploy-key bootstrap](#automatic-deploy-key-bootstrap)
- [First publication and activation](#first-publication-and-activation)
- [Polling and activation](#polling-and-activation)
- [User-manager shutdown during activation](#user-manager-shutdown-during-activation)
- [Pause, retention and recovery](#pause-retention-and-recovery)
- [Local emergency changes without Git](#local-emergency-changes-without-git)
    - [Pause and prepare a separate working copy](#pause-and-prepare-a-separate-working-copy)
    - [Build and activate locally](#build-and-activate-locally)
    - [Restore an already built generation](#restore-an-already-built-generation)
    - [Return to GitOps](#return-to-gitops)
- [Weekly Nixpkgs updates](#weekly-nixpkgs-updates)
- [Validation commands](#validation-commands)

<!-- /TOC -->

For DNS-blocked fetches, RPC failures or interrupted switches, see [comin troubleshooting](troubleshooting.md).

## Sources and current scope

Edit the flake on the Mac and publish reviewed changes to the nixfleet repo. All four flake hosts (`wy-elo2`, `wy-q1rs`, `raspi-u5mi` and `raspi-5zhd`) enable comin. Q1RS already uses GitOps; Elo2 and both Pis require an initial activation and deploy-key registration. `/etc/nixos` on Q1RS is not comin's source of configuration; it is the old installation snapshot if it has not yet been moved aside.

The flake imports the shared comin configuration and selects the architecture-specific comin package for every host. Its module and executable come from the same locked upstream input. The Pis retain their pinned NixOS 25.05 base. Existing Nixpkgs and Disko revisions are retained.

## Automatic deploy-key bootstrap

The `comin-ssh-key.service` oneshot runs before, and is required by, comin. It:

1. Creates `/var/lib/comin/ssh` with mode 0700.
2. Generates an Ed25519 private key only if it does not exist.
3. Preserves an existing private key and derives its public key with exactly one `comin@<hostname>` comment, replacing any stored or duplicated comment in the public-key file.
4. Uses mode 0600 for the private key and 0644 for its public counterpart.
5. Fails instead of replacing an invalid or encrypted existing private key.

The private key remains on the host and is never included in Git or the Nix store. Public-key generation is repeated safely on boot; the private key is stable across service restarts and reboots. Normal Nix builds do not execute this bootstrap service. It runs when the configuration is activated on the host.

The bootstrap oneshot uses `restartIfChanged = false` so a script update cannot stop its dependent comin agent during a self-deployment. Updates take effect at the next boot or a deliberate coordinated restart of `comin-ssh-key.service` and `comin.service` outside an active deployment. See [the recovery procedure](troubleshooting.md#rpc-connection-refused-after-a-switch).

No API token from the git server is needed for this initial process. After activation, read:

```sh
sudo cat /var/lib/comin/ssh/id_ed25519.pub
```

In the git server, open the repos settings -> deploy Keys and register each host's public key as `comin@<hostname>`, with read access only. Until the key is authorized, comin's fetch attempts will fail; registering the key allows subsequent polls to work. If an appropriate private key already exists at the configured path, it is reused.

Configure the repository URL and independently verified Git server SSH host key in `site/services/comin.nix`; this guide uses `git.example.org` as a placeholder. A real server-key rotation requires an independently verified update of that public host key.

## First publication and activation

At the beginning of this setup the repository had no commits and the remote had no branches. Before GitOps can work, the complete prepared source must be committed and pushed to `main`, including the new hardware file and comin module. Review the staged and unstaged changes on the Mac before publishing. The setup work does not automatically commit or push on your behalf.

comin itself needs one initial deployment on each host using the build/test/switch workflow. Build the complete system on a matching Linux builder: `x86_64-linux` for the Wyse hosts or `aarch64-linux` for the Pis. After a successful build, activate the reviewed output once to install the service and generate the key. This bootstrap does not require a pre-existing Git checkout or a working deploy key.

After the public key is registered and `main` is published, validate repository access from each host without using a personal SSH identity:

```sh
sudo env GIT_SSH_COMMAND='ssh -i /var/lib/comin/ssh/id_ed25519 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes' \
  git ls-remote ssh://git@git.example.org/nix/nixfleet.git refs/heads/main
```

A commit ID for `refs/heads/main` is required. Successful authentication to an empty repository alone does not establish a usable deployment source.

## Polling and activation

- Poll interval: 30 seconds during testing.
- Main branch: `main`, operation `switch`.
- Testing branch: `testing-<hostname>`, operation `test`.
- Builds and activations run automatically. The shared `deployConfirmer.mode` default is `"without"`; hosts can explicitly select `"manual"` or `"auto"`.
- The exporter listens on `0.0.0.0:4243`; its firewall port is opened on every flake host.
- Channel-based automatic upgrades are disabled on every flake host.

On each host after bootstrap:

```sh
sudo systemctl status comin-ssh-key comin --no-pager
sudo journalctl -u comin -n 80 --no-pager
sudo comin status
sudo comin confirmation show
```

When switching from manual confirmation to automatic activation, accept this configuration change once using the currently running manual mode:

```sh
sudo comin confirmation accept
```

A testing branch must be based on the current main branch. The `test` operation changes the running system but does not select a new default boot generation. Promote tested changes while preserving ancestry, then let comin deploy `main` with `switch`. Test boot changes with a separate reboot and serial-console access.

Protect `main` in the git server after its first publication: no force pushes, and use reviewed changes with appropriate checks. Testing branches also grant the ability to propose a running system configuration and need controlled write access.

## User-manager shutdown during activation

`site/services/logind.nix` sets `UserStopDelaySec=60s` for every host. It uses `services.logind.settings.Login.UserStopDelaySec = lib.mkDefault "60s"` on releases with the native settings option and `services.logind.extraConfig` on older releases. Host configuration can override the site default through the corresponding native option.

This delays shutdown of a user's systemd manager for 60 seconds after their last session ends. A short SSH session followed by a Comin deployment can otherwise cause logind to stop the user manager while NixOS is reloading its units. The observed failure reports `user activation ... failed`, `Connection is closed` and switch exit status 4. The longer delay reduces the likelihood of this race. The countdown starts at logout, so it does not guarantee that every activation completes before shutdown. User services can continue running during this additional delay.

NixOS does not automatically restart `systemd-logind` when its configuration changes. After deployment, the setting takes effect at the next boot or after an explicit `sudo systemctl restart systemd-logind`. Check the running value with `busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager UserStopDelayUSec`; 60 seconds is returned as `t 60000000`.

## Pause, retention and recovery

The shared comin configuration also enables automatic reboots when a successful boot deployment requires one. Without an explicit schedule the reboot is immediate; `nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";` defers the check to the configured calendar time. See [automatic reboot configuration](reboots.md). The separate NixOS channel updater remains disabled; its `allowReboot` option does not control this mechanism.

```sh
sudo comin suspend
sudo comin status
sudo comin resume
```

Suspension stops new builds and deployments; it is not an interruption of an already-running deployment. For a complete service stop, use `sudo systemctl stop comin`; starting it again resumes the configured service. A service stop alone is not a persistent pause across reboot.

comin retains up to ten boot-entry deployments, ten successful deployments and twenty deployments overall, in addition to its handling of the running/booted systems. GRUB lists ten generations. The separate generation-pruning timers on both Wyse hosts are removed so that retention is managed by comin. The daily Nix garbage collection remains enabled and respects live store roots.

Keep `/var/lib/comin`, including its deploy key and state. Deleting it loses the key, deployment history and remembered main commit. Do not use state deletion to recover from a failed build. Diagnose the logs, suspend the agent, and repair the configuration through Git. Retain the tested serial-access USB recovery image and external installation export until GitOps recovery has also been exercised.

## Local emergency changes without Git

Local NixOS administration remains possible on every comin-managed host. Git is the normal source of truth; an emergency change is a temporary divergence that must subsequently be reconciled with the central repository. Losing access to Git does not stop the running system or remove existing system generations.

### Pause and prepare a separate working copy

```sh
sudo comin suspend
sudo comin status
```

Suspension prevents new builds and deployments but does not interrupt a deployment that has already started. Wait for it to finish before changing the system manually. Our reboot checker also skips a paused agent. Check the pause state again after an agent restart or reboot rather than assuming it remains unchanged. If the agent cannot be controlled, stop it with `sudo systemctl stop comin` and verify it is stopped; reassess its state after any subsequent activation.

Comin stores a bare Git repository at `/var/lib/comin/repository`, not a working checkout. Copying that directory with `cp -a` copies Git metadata and does not put `flake.nix` at the destination root. Export the intended fetched revision into a separate source directory instead. The following example uses `origin/main` and assumes `/root/nixfleet-emergency` does not exist yet:

```sh
nixfleet_commit=$(sudo git --git-dir=/var/lib/comin/repository rev-parse --verify 'refs/remotes/origin/main^{commit}')
printf '%s\n' "$nixfleet_commit"
sudo git --git-dir=/var/lib/comin/repository archive \
  --output=/root/nixfleet-emergency.tar "$nixfleet_commit"
sudo mkdir /root/nixfleet-emergency
sudo tar -xf /root/nixfleet-emergency.tar -C /root/nixfleet-emergency
sudo test -f /root/nixfleet-emergency/flake.nix
```

Check the printed commit ID against the revision you intend to use before building; a fetched commit need not match the currently active generation. For recovery from a bad change, replace the ref in `rev-parse` with the retained known-good commit ID shown by `comin status` or deployment history. Make changes only in the exported source directory. Keep its existing `flake.lock`; do not update inputs during an offline recovery. The archive contains the tracked source files without Git metadata; this fleet currently has no Git submodules. If the required objects are unavailable, supply a previously saved source copy. An old `/etc/nixos` snapshot is not automatically the current GitOps configuration.

### Build and activate locally

For Q1RS, initially activate without changing the boot default:

```sh
sudo nixos-rebuild test --offline \
  --flake path:/root/nixfleet-emergency#wy-q1rs
```

Replace `wy-q1rs` with the actual flake hostname on another machine. `path:` includes new files in the working copy even if they have not been added to Git. Validate the repaired service and the existing SSH or serial access. A `test` activation is temporary: after a reboot, the previously selected boot generation is used.

If the emergency configuration must also become the boot default, use:

```sh
sudo nixos-rebuild switch --offline \
  --flake path:/root/nixfleet-emergency#wy-q1rs
```

This creates a generation in the normal system profile and updates the boot configuration. It does not add the change to comin's deployment history or publish it to Git. Native configuration files managed through `/etc` should be changed through the copied Nix configuration rather than edited in place.

`--offline` is useful when all required inputs and build artifacts are already local. The running system closure alone does not guarantee that flake sources, compilers or other build-time dependencies survived garbage collection. Missing inputs or dependencies can still make a new build impossible. If only the Git server is unreachable while binary caches remain available, omitting `--offline` may allow missing store paths to be fetched; the required Git sources must still be available. Retained system generations and an external recovery export are separate recovery assets, not guarantees of arbitrary offline rebuilds.

### Restore an already built generation

If rebuilding is impossible, list the retained comin boot deployments locally:

```sh
sudo comin deployment list --boot
```

Choose a known-good deployment and use its listed `out path` with `sudo /nix/store/KNOWN-GOOD-SYSTEM/bin/switch-to-configuration switch`, replacing the placeholder with that exact path. This activates existing store contents without a build or Git access and updates the boot default. If the machine cannot be reached over SSH, select a retained generation through its boot menu using the local or serial console. Switching generations does not revert application data or database migrations.

### Return to GitOps

Transfer the intended change to the central repository, review it, run the normal checks and push it. Before resuming the host, inspect `sudo comin status` for any queued or previously built deployment that could replace the emergency configuration. Then resume and trigger a fetch:

```sh
sudo comin resume
sudo comin fetch
sudo comin status
```

If the agent was stopped rather than suspended, start it with `sudo systemctl start comin` and inspect its state. Confirm a deployment when the host's confirmation mode requires it. Verify the deployed commit and `/run/current-system` before treating recovery as complete. The configured automatic reboot policy applies again once comin is resumed.

If Git is unchanged and the goal is to discard the local emergency activation, `fetch` alone may not redeploy that same commit. First inspect `sudo comin deployment latest` and ensure it identifies the exact successful deployment you want. Only then explicitly resubmit it:

```sh
sudo comin deployment submit-latest --operation switch
```

This is a direct manual deployment request, not a fetch or a Git rollback. In the pinned comin version it goes directly to the deployer rather than through the normal confirmation stage. The latest deployment is not necessarily the latest successful or desired deployment, so do not run it blindly after a failure or a testing-branch deployment. It can also trigger the configured reboot policy. Prefer publishing a new reviewed Git commit when the desired recovery state differs from that deployment.

Normal `nixos-rebuild switch` uses `/nix/var/nix/profiles/system`; comin uses `/nix/var/nix/profiles/system-profiles/comin`. Both can change the boot default. Comin retention manages its own deployments and does not reproduce the old rule of keeping at least five normal-profile generations while pruning those older than 30 days. Retain a known-good fallback through the transition, then review and separately clean obsolete manual generations. Avoid permanently alternating manual and comin deployments without accounting for both profiles.

These commands document the recovery procedure; a complete offline rebuild and recovery cycle has not yet been rehearsed on the hosts.

## Weekly Nixpkgs updates

[Update Nixpkgs](../.forgejo/workflows/update-nixpkgs.yaml) runs on a schedule and can also be started manually from Forgejo Actions on `main`. Enable Actions on the repository and use `main` as its default branch. The `linux` runner must support Docker job images and reach Forgejo, Docker Hub, GitHub and the Nix binary cache. The job token needs permission to push to `main`. Branch protection still applies.

The job updates stable and unstable Nixpkgs and evaluates one system per architecture without building it. The representatives are `wy-q1rs` (`x86_64-linux`, including the OpenSearch server) and `raspi-u5mi` (`aarch64-linux`). Local `just update` still evaluates all hosts. It compares the result with the original lockfile and allows only the locked values of the root `nixpkgs` and `nixpkgs-unstable` inputs to change. Both Pis stay on their fixed NixOS 25.05 base (`nixpkgs-pi`). Packages selected separately from unstable, such as Atuin, can still change on the Pis.

An unchanged lockfile produces no commit. A successful update pushes only `flake.lock` directly to `main`. If another commit wins the race, the push fails safely. Rerun the workflow on the new revision. Comin then builds and activates the published revision and may [reboot hosts](reboots.md). Check the Actions log for update failures and run `git fetch origin` followed by `just status origin/main` for deployment progress.

## Validation commands

Use `just exec '<command>' [hosts...]` to run a command on the fleet over SSH. The default host list comes from the local flake's `nixosConfigurations`. Optional hostnames select a subset and are validated against that list before any remote command runs. Hosts run in parallel, output lines include their hostname, and a remote command or SSH failure produces a nonzero exit status after the remaining commands finish. Quote the command to keep pipes, variables and redirects for the remote shell. Execution requires noninteractive SSH authentication; commands run without a terminal or standard input.

```sh
just exec 'hostname'
just exec 'df -h /data' wy-q1rs wy-elo2
just exec 'printf "%s\\n" "$HOSTNAME"; systemctl --failed' wy-q1rs
just fetch
just fetch wy-q1rs raspi-u5mi
```

`just fetch` invokes the same executor with `sudo -n comin fetch`, using each host's configured sudo access. A successful fetch can advance the normal comin deployment process. Use `just status` to inspect deployment progress afterwards.

Use `just status` after pushing to see deployment progress for every host listed in the local flake. The target defaults to the local `HEAD`; `just status <revision>` selects another commit. The command resolves local Git revisions, queries hosts in parallel through their SSH aliases and reads `sudo -n comin status --json`, `/run/current-system` and `/proc/uptime`. It requires local Python 3 and noninteractive SSH and sudo access on each host. It does not fetch, build, deploy or reboot anything.

The table reports the target commit, deployment state, comin's reboot flag and host uptime. `UPTIME` shows time since boot as `HH:MM:SS` with a day count for longer runs, or `?` when unavailable. `applied` requires a successful deployment of the target whose output matches the running system. `already current` means comin has evaluated the target to the same system path that is already running, even if no new deployment was recorded. Testing activations are labelled separately. Offline hosts, paused agents, failures and pending confirmations remain visible; an old successful deployment alone does not prove that the target is current. A row is a snapshot, not a continuous check. Uncommitted changes are excluded from the target, and an unpushed local commit remains pending until comin sees it. This inspection command prints pending and failed host states without treating them as a global command failure; setup errors such as an invalid local revision do fail the command.

To preview package changes before publishing, update the local lockfile and compare the local configuration with a target's running system:

```sh
just update
just diff '<hostname>'
# Optional SSH login override:
just diff '<hostname>' 'user@host.example.org'
```

`just diff` evaluates the selected host's build derivation from the current local source, including uncommitted and untracked files, using its locked inputs. It copies that derivation and its required build sources to the target's Nix store using `nix copy` over SSH, avoiding unused flake inputs such as development tools. It builds the derivation there and uses `nix store diff-closures` to report added, removed and changed package versions and significant size differences, including runtime dependencies. SSH configuration determines the login unless an explicit SSH target is supplied. The target needs Nix and permission to import source paths into its store. The build can consume CPU, disk space and downloads, but does not activate the candidate, change system profiles or reboot. Its temporary build root is removed after comparison; store contents remain subject to normal garbage collection.

The lockfile must match the flake inputs; the comparison refuses implicit input updates. Run `just update` first if the input URLs have changed. The baseline is the system running on that target after the candidate build finishes, so the result includes any existing drift as well as local configuration and input changes. Comin remains active and may deploy independently. This is a package summary, not a complete configuration diff or a guarantee of successful activation. `just diff-lock` separately previews possible input updates without modifying the local lockfile.

`just eval` rejects input changes that would require updating the lockfile. This also applies to transport changes between `github:` and `git+https:`. Keep `flake.nix` and `flake.lock` consistent before publishing; see [lockfile evaluation troubleshooting](troubleshooting.md#evaluation-fails-because-the-lockfile-needs-changes).

From the repository root, the Justfile provides the normal entry points:

```sh
just check
just test
just eval
just config wy-q1rs services.comin
```

`just check` evaluates the flake and runs its checks on the local platform. `just test` reruns the reboot and fleet status test check, including ShellCheck, with `--rebuild` and visible build logs. `just check` retains normal Nix caching. `just eval` evaluates all supported platforms without builds or test execution. These commands use `path:` to include source files before they are added to Git and do not update `flake.lock`. `just config <hostname> <configtree>` prints the selected effective configuration as JSON, for example `just config raspi-u5mi networking`. This inspection command also requires local `jq`. Only Nix and Just are needed locally for the check commands; the check's Bash, Python, jq and ShellCheck come from Nixpkgs. Comin host builds and the weekly update workflow do not execute the test suite.

On a matching Linux builder:

```sh
nix build "path:$PWD#nixosConfigurations.wy-q1rs.config.system.build.toplevel" --no-link
```

Evaluation on macOS does not prove Linux build success, activation, remote Git access or physical boot. Building or activating the system does not execute Disko's destructive partitioning script.
