# Automatic reboots after comin deployments

<!-- TOC -->

- [Immediate reboot default](#immediate-reboot-default)
- [Reboot at a configured time](#reboot-at-a-configured-time)
- [Disable or inspect](#disable-or-inspect)
- [Local checks](#local-checks)

<!-- /TOC -->

All hosts created by `mkHost` use the shared `modules/services/comin-reboot.nix` module. `site/services/comin.nix` enables automatic reboot checks. The default schedule runs immediately when a successful deployment requires a reboot. The standalone implementation defaults automatic reboot checks to disabled. Configure a calendar time in a host's `default.nix` or `configuration.nix` to defer the check instead. Deployment confirmation and reboot timing are independent: a manually confirmed deployment can also trigger an automatic reboot.

## Immediate reboot (default)

```nix
nixfleet.services.comin.reboot.at = null;
```

After a successful deployment, comin's `postDeploymentCommand` starts `comin-reboot.service` asynchronously. The checker waits up to 60 seconds for comin to become idle, including short agent restarts. It also runs when the comin service starts, so an already pending reboot can be handled when the module is first installed. Failed deployments do not trigger the hook.

For `switch`, the checker compares the deployed and booted kernel paths, matching comin's reboot detection without relying on its status flag having been updated already. An unchanged kernel does not trigger a reboot. A successful `boot` deployment can also require a reboot to activate the prepared generation. This mechanism does not detect every possible boot-time-only change, such as a kernel-command-line change with an unchanged kernel.

The checker requires a successful `switch` or `boot` deployment and verifies that comin's boot profile still points to its output. It skips failed or queued deployments, paused comin, unavailable status information, and a different manually activated runtime system. A `test` deployment never causes an automatic reboot. The check uses comin's own profile under `/nix/var/nix/profiles/system-profiles/comin`.

## Reboot at a configured time

For example, to check every day at 04:00:

```nix
nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
```

The value is a systemd `OnCalendar` expression, not a time window. It uses the host's timezone unless the expression specifies one. Hosts currently use `Europe/Berlin`. Different times can be assigned to different hosts, such as 04:00 and 04:15.

In this mode, the deployment hook and startup check are disabled. `comin-reboot.timer` runs the checker at the configured time, with one-second timer accuracy and no randomized delay. The checker reboots only if the latest deployment and kernel checks permit it. It skips an active deployment or an unavailable agent; the next attempt is at the next calendar occurrence.

`Persistent = false` prevents missed calendar occurrences from causing a catch-up reboot at boot or timer activation. A host that is powered off at its scheduled time waits for the next occurrence. See the [systemd timer documentation](https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html) for calendar and persistence semantics.

## Disable or inspect

To disable automatic reboots on a host:

```nix
nixfleet.services.comin.reboot.enable = false;
```

On the host:

```sh
sudo comin status
sudo journalctl -u comin-reboot.service --no-pager
systemctl list-timers comin-reboot.timer
```

The timer exists only in scheduled mode. The checker logs the reason for a skipped or requested reboot. `sudo systemctl start comin-reboot.service` runs a check immediately, including when a later calendar time is configured. `sudo comin suspend` also prevents the checker from requesting a reboot while the agent is paused.

The first activation of this module can immediately reboot a host with a successful deployment and a pending kernel change. Configure the desired time before publishing if this is unsuitable. Repository changes do not activate the module until deployed.

## Local checks

```sh
just test
```

The `comin-reboot` flake check is defined in `tests/comin-reboot.nix` and registered in `flake.nix`. It runs ShellCheck and the Python tests with dependencies from the pinned stable Nixpkgs input. It is available for `aarch64-linux`, `x86_64-linux`, `aarch64-darwin` and `x86_64-darwin`. `just test` reruns this check for the local platform using `--rebuild` and prints the test log; `just check` runs it through `nix flake check` and also evaluates the host configurations. `just eval` evaluates all platforms without running tests. `just check` can reuse a successful cached check when its inputs have not changed; `just test` always executes it again.

The tests use one shared replacement program for comin, symlink lookups, sleep and systemctl. Four test groups cover 21 scenarios, including failed, paused, pending and test deployments, kernel and boot-profile differences, and agent restarts. Each scenario gets its own temporary directory and state. The tests do not connect to hosts or reboot the machine running them.

The tests run when the flake check is built, not during ordinary comin host builds or every Git push. No CI job or Git hook is installed by this change. A successful check on macOS does not establish a Linux build, systemd integration or a live reboot cycle.
