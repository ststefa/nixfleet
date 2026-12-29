# Deployment and recovery

Comin polls Git at the interval set in the [site policy](../site/services/comin.nix). Each host builds its own configuration and activates `main` with `switch`, which also selects the next boot generation. By default a successful kernel change triggers an [automatic reboot](#automatic-reboots). See [installation and enrollment](installation.md) for the initial handover.

See [the system lifecycle](lifecycle.md) for the differences between a successful build, a live activation and a verified boot.

## Follow a deployment

Each host progresses through a rollout independently. The fleet status compares the requested Git revision with each host’s deployment and shows where further investigation is needed.

From the checkout, compare the hosts with the latest published revision.

```sh
git fetch origin
just status origin/main
```

`just status` defaults to local `HEAD`. An automated commit can leave your checkout behind. The command queries hosts over SSH and requires Python 3 locally and noninteractive sudo on each host.

| Status | Meaning |
| --- | --- |
| `waiting for commit` | Comin reports no matching generation. Check the target revision first. The host may already be ahead. |
| `building` or `deploying` | Work is still in progress. |
| `applied` | The successful deployment matches the running system. Check `REBOOT` separately. |
| `already current` | The requested revision evaluates to the system already running. |

`REBOOT` shows whether Comin currently reports a pending reboot. `UPTIME` shows time since boot. To verify a kernel rollout, run `just exec 'uname -r; uptime'`. For a stalled host, check `sudo comin status` and the [troubleshooting guide](troubleshooting.md).

## Control activation

Comin can activate a change automatically, wait for approval, or apply a temporary test on a single host. The choice determines when a built configuration affects the running system.

Choose [immediate, delayed or manual activation](lifecycle.md#choose-when-changes-take-effect) per host. A change to the approval policy still follows the policy running on that host.

Use `just fetch <hostname>` to request an early poll. This can start a deployment. For manual approval, set `nixfleet.services.comin.deployConfirmer.mode = "manual";` on the host. Review `sudo comin confirmation show` before accepting with `sudo comin confirmation accept`.

For a temporary activation, branch from current `main` and push to `testing-<hostname>`. Comin runs `test` on that machine, changing the live system while preserving its boot default. To test a new kernel and boot before a fleet rollout, follow [the single-host boot test](#test-a-boot-on-one-host). Promote the tested changes to `main` while preserving ancestry. Restrict write access to both branches because either can change a running host.

## Test a boot on one host

This procedure tests a fleet change on one host before publishing it to `main`. A testing branch activates services but does not select a new boot generation. The manual boot preparation below uses the exact system already built and tested by Comin. It changes the normal NixOS system profile, which is separate from Comin's profile and deployment history.

Before starting, identify a working boot entry and ensure you can reach the console and select it if the host does not return over SSH. A system rollback does not undo application data or database migrations. Check that the host has enough free space and that any affected services have an appropriate recovery plan.

### Build and activate the test branch

The host-specific testing branch lets Comin build and activate the candidate on the pilot host while the rest of the fleet continues following `main`. This first stage checks the live configuration without changing the boot default.

From a checkout based on the current `main`, evaluate and review the change. For example, to test on `wy-q1rs`:

```sh
just eval
just check
just diff wy-q1rs
```

`just diff` builds on the target without activating the result. Inspect the remote testing branch before using it: `git fetch origin` followed by `git branch -r --list 'origin/testing-wy-q1rs'`. Do not overwrite another test. Commit the reviewed changes on `testing-wy-q1rs` and push that branch. Only the matching host follows it; Comin requires the testing branch to be based on the current `main`.

Comin polls periodically. To request an earlier poll, run `just fetch wy-q1rs`; this can immediately start a deployment. On the host, use `sudo comin status` and `sudo journalctl -fu comin` to follow it. Confirm the Deployer reports a successful `test` of the intended commit from `origin/testing-wy-q1rs`, and record its `Outpath`. Verify SSH, services, networking and any application behavior affected by the change.

### Prepare and verify the boot

To test the kernel and startup, select the verified candidate as a boot generation and restart the host. Comin is paused during preparation so that it does not deploy another revision while the boot selection is being changed.

On the host, pause Comin and inspect its status. Wait for any active deployment to finish before proceeding.

```sh
sudo comin suspend
sudo comin status
```

Confirm `Is suspended: yes`, a successful test deployment, the intended commit and its output path. Compare the output path with `readlink -f /run/current-system`. Do not continue if they differ or the candidate is not the one you reviewed.

Set `candidate` to the verified **Deployer Outpath**, then register it in the normal system profile and update the bootloader. This does not reboot the host. If bootloader preparation fails after the profile has changed, investigate and restore a known-good boot selection before rebooting.

```sh
candidate=/nix/store/REPLACE-WITH-VERIFIED-DEPLOYER-OUTPATH
sudo nix-env --profile /nix/var/nix/profiles/system --set "$candidate" &&
  sudo "$candidate/bin/switch-to-configuration" boot
```

Check `readlink -f /nix/var/nix/profiles/system` and `sudo bootctl status` on a systemd-boot host. The default boot entry and its `init=` path must identify the candidate; also confirm that the known-good entry remains available. Check the actual bootloader on hosts using another setup. Reboot only after these checks.

After the host returns, compare the running and booted paths and check the kernel and services:

```sh
nixos-version
uname -r
readlink -f /run/current-system
readlink -f /run/booted-system
systemctl --failed
sudo comin status
```

The booted path should match the candidate. Verify the affected applications, mounts, network and firewall separately; a clean systemd status does not establish that they work. Recheck Comin's suspension after a reboot or service restart: do not assume that a previous pause persists.

### Promote and reconcile

Once the pilot test is satisfactory, the tested commit can be published to the fleet. The pilot also needs its manually selected system and Comin’s deployment state checked against the published revision.

Before merging, fetch `main` again and check that the tested commit is included and that any intervening changes have been reviewed. Publishing the merge to `main` makes it available to the entire fleet. Hosts using the shared release can switch and automatically reboot after a kernel change; hosts with a separate release pin continue using that pin. Plan the rollout and recovery accordingly.

On the pilot host, inspect `sudo comin status` and any pending deployment. If it is still suspended, use `sudo comin resume`; `sudo comin fetch` requests an immediate poll and may start a deployment. Verify the resulting `main` revision, deployment operation, running and booted paths, and bootloader default. A manually selected system profile and Comin's deployment history are separate, so check the observed result rather than assuming the merge has reconciled both. Follow the [fleet rollout](#follow-a-deployment) on the other hosts.

## Automated Nixpkgs updates

The fleet tracks package revisions in Git so hosts using the same input can reproduce the same package selection even when they deploy at different times. The [Comin module](../modules/services/comin.nix) disables the separate NixOS upgrade timer. Publishing a reviewed lockfile change follows the same deployment path as a configuration change.

[Forgejo Actions](../.forgejo/workflows/update-nixpkgs.yaml) runs on a schedule or on manual dispatch from `main`. The job updates stable and unstable Nixpkgs, checks that other inputs stay pinned and evaluates one host per architecture. It pushes only a changed lockfile. Comin handles the builds and rollout.

The repository needs Actions enabled, a `linux` runner with Docker and a job token allowed to push to `main`. Check the Actions log if no commit appears. If another push won the race, rerun against the latest revision.

## Local emergency changes without Git

When a host needs repair before a change can be published, an existing generation or a local rebuild can restore access. The following steps pause Comin, prepare the repair and then return the host to Git-managed deployment.

On the affected host, run `sudo comin suspend` and check `sudo comin status`. Wait for any active deployment to finish. Recheck the pause after restarting Comin or rebooting.

### Restore an already built generation

An existing bootable generation can restore a known-good system without rebuilding it from Git. Choose a generation whose configuration is suitable for the host’s current state.

Use `sudo comin deployment list --boot` to find a known-good system. Run its `<out-path>/bin/switch-to-configuration switch` as root or select a retained generation in the boot menu if SSH is unavailable. A system rollback does not undo application data changes or database migrations.

### Rebuild from a local revision

Comin keeps a bare repository. Export a verified commit to a fresh directory and keep its lockfile. Substitute a known-good commit for the remote ref if the latest fetched revision is faulty.

```sh
repo=/var/lib/comin/repository
revision=$(sudo git --git-dir="$repo" rev-parse --verify 'refs/remotes/origin/main^{commit}')
echo "$revision"
work=$(mktemp -d)
sudo git --git-dir="$repo" archive "$revision" | tar -x -C "$work"
```

After verifying the revision, edit the exported files and test the repair. Offline builds require all inputs and build dependencies to be available locally.

```sh
sudo nixos-rebuild test --offline --flake "path:$work#$(hostname -s)"
```

Verify access and services. Use `switch` instead of `test` only if the repair must survive reboot. A local rebuild uses the normal NixOS profile, separate from Comin's deployment history.

### Return to GitOps

The local repair and Comin’s recorded deployment may differ until the change is published and the host has followed it. Check both before relying on automatic deployment again.

Reconcile the repair with the central repository and publish it. Inspect pending deployments before running `sudo comin resume` and `sudo comin fetch`. Verify the resulting revision and running system.

## Validation commands

Different checks answer different questions: evaluation catches configuration errors, tests exercise specific behavior, and a host build previews the candidate without activating it.

Run `just eval` to evaluate all hosts and checks without building them. Run `just check` to evaluate the flake and build all checks available on the current platform; Nix can reuse cached results. Run `just test` when you want to rerun the script test suite and see its output, even if its result is cached. It covers reboot decisions, fleet status, secrets handling and ShellCheck, but does not run every check in the flake. If the test result is missing, the first invocation builds it before rerunning it.

To preview changes, `just diff-lock` shows input updates and `just diff <hostname>` builds the candidate on the target for a package comparison without activation. See the [Justfile](../Justfile) for other commands.

## Automatic reboots

After a successful `switch`, the fleet checks whether the deployed kernel differs from the booted kernel. The default is to reboot immediately when required. An unchanged kernel can still require a manual reboot for changes such as kernel command-line arguments.

A `boot` deployment can require a restart to activate its prepared generation. A temporary `test` activation never triggers one. The check skips paused or unsuccessful deployments and protects a different manually activated system.

### Choose a maintenance time

The reboot check can run at a scheduled local time when an immediate restart would be disruptive. The configuration below applies that schedule to an individual host.

Set a host's local check time in its configuration. Stagger machines that provide the same service.

```nix
nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
```

A missed check waits for the next scheduled time. Set `at = null;` for immediate checks or `nixfleet.services.comin.reboot.enable = false;` to manage reboots manually.

### Verify a reboot

Deployment success alone does not establish that the host has booted the intended kernel. Check both the rollout state and the running kernel after the restart.

Check `just status` and confirm the running kernel with `uname -r`. On the host, inspect `sudo journalctl -u comin-reboot.service` for the decision. The service runs once per check and normally appears inactive afterwards. Only scheduled checks have a timer.

See the [reboot policy](../modules/services/comin-reboot.nix) for the implementation.
