# Deployment and recovery

Comin polls Git at the interval set in the [site policy](../site/services/comin.nix). Each host builds its own configuration and activates `main` with `switch`, which also selects the next boot generation. By default a successful kernel change triggers an [automatic reboot](#automatic-reboots). See [installation and enrollment](installation.md) for the initial handover.

See [the system lifecycle](lifecycle.md) for the differences between a successful build, a live activation and a verified boot.

## Follow a deployment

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

Choose [immediate, delayed or manual activation](lifecycle.md#choose-when-changes-take-effect) per host. A change to the approval policy still follows the policy running on that host.

Use `just fetch <hostname>` to request an early poll. This can start a deployment. For manual approval, set `nixfleet.services.comin.deployConfirmer.mode = "manual";` on the host. Review `sudo comin confirmation show` before accepting with `sudo comin confirmation accept`.

For a temporary activation, branch from current `main` and push to `testing-<hostname>`. Comin runs `test` on that machine, changing the live system while preserving its boot default. Promote the tested changes to `main` while preserving ancestry. Restrict write access to both branches because either can change a running host.

## Automated Nixpkgs updates

The fleet tracks package revisions in Git so hosts using the same input can reproduce the same package selection even when they deploy at different times. The [Comin module](../modules/services/comin.nix) disables the separate NixOS upgrade timer. Publishing a reviewed lockfile change follows the same deployment path as a configuration change.

[Forgejo Actions](../.forgejo/workflows/update-nixpkgs.yaml) runs on a schedule or on manual dispatch from `main`. The job updates stable and unstable Nixpkgs, checks that other inputs stay pinned and evaluates one host per architecture. It pushes only a changed lockfile. Comin handles the builds and rollout.

The repository needs Actions enabled, a `linux` runner with Docker and a job token allowed to push to `main`. Check the Actions log if no commit appears. If another push won the race, rerun against the latest revision.

## Local emergency changes without Git

On the affected host, run `sudo comin suspend` and check `sudo comin status`. Wait for any active deployment to finish. Recheck the pause after restarting Comin or rebooting.

### Restore an already built generation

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

Reconcile the repair with the central repository and publish it. Inspect pending deployments before running `sudo comin resume` and `sudo comin fetch`. Verify the resulting revision and running system.

## Validation commands

Run `just eval` to evaluate all hosts and checks without building them. Run `just check` to evaluate the flake and build all checks available on the current platform; Nix can reuse cached results. Run `just test` when you want to rerun the script test suite and see its output, even if its result is cached. It covers reboot decisions, fleet status, secrets handling and ShellCheck, but does not run every check in the flake. If the test result is missing, the first invocation builds it before rerunning it.

To preview changes, `just diff-lock` shows input updates and `just diff <hostname>` builds the candidate on the target for a package comparison without activation. See the [Justfile](../Justfile) for other commands.

## Automatic reboots

After a successful `switch`, the fleet checks whether the deployed kernel differs from the booted kernel. The default is to reboot immediately when required. An unchanged kernel can still require a manual reboot for changes such as kernel command-line arguments.

A `boot` deployment can require a restart to activate its prepared generation. A temporary `test` activation never triggers one. The check skips paused or unsuccessful deployments and protects a different manually activated system.

### Choose a maintenance time

Set a host's local check time in its configuration. Stagger machines that provide the same service.

```nix
nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
```

A missed check waits for the next scheduled time. Set `at = null;` for immediate checks or `nixfleet.services.comin.reboot.enable = false;` to manage reboots manually.

### Verify a reboot

Check `just status` and confirm the running kernel with `uname -r`. On the host, inspect `sudo journalctl -u comin-reboot.service` for the decision. The service runs once per check and normally appears inactive afterwards. Only scheduled checks have a timer.

See the [reboot policy](../modules/services/comin-reboot.nix) for the implementation.
