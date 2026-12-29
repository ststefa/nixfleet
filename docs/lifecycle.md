# From Git commit to running system

A Git commit describes the whole fleet. Each host builds its own system from that revision. Several commits can produce the same system on a host, for example when a change only affects another machine.

## What changes during deployment

A deployment moves through several distinct states. Comparing them shows whether a change is merely built, active now, or actually used at boot.

| State | What it tells you | Where to check |
| --- | --- | --- |
| Desired | The revision the host should follow | The configured Git branch, normally `main` |
| Built | A candidate system is available for this host | Builder in `sudo comin status` |
| Active | The host has switched to a system configuration | Deployer in `sudo comin status` and `/run/current-system` |
| Selected for boot | The generation expected on the next normal boot | The bootloader's default entry |
| Booted | The generation used at startup and the kernel running now | `/run/booted-system` and `uname -r` |

For example, a kernel update can show `applied` while the old kernel is still running. A service-only change can leave the active and booted generations different without requiring a reboot.

## Choose when changes take effect

Comin normally activates a successful build immediately. A host can instead wait for manual approval or accept automatically after a delay. A delay gives an operator time to intervene. Choose manual approval when the change must wait for an explicit decision. See the [host examples](../hosts/example/configuration.nix).

The activation method determines what persists. `test` changes the running system until the next activation or reboot. `boot` prepares the next startup while leaving the running system alone. `switch` changes both. [Reboot policy](deployment.md#automatic-reboots) controls when a required restart happens. Scheduling a reboot for the night still allows a daytime switch to restart services.

## Decide what to verify

Each check establishes a different part of the deployment. Choose the checks that cover the change and its operational impact.

- **Evaluation** checks whether Nix can construct the host configuration. Run `just eval` across the fleet to catch incompatible options and failed assertions.
- **Tests** exercise the behavior covered by the checks available on the current platform. Run `just check` before publishing; Nix may reuse cached results. `just test` reruns the script test suite even when cached, but does not run every flake check. Comin does not run the test suite as part of deployment.
- **A build** establishes that the candidate can be produced. `just diff <hostname>` builds on the target without activation. An empty package diff can still hide changes to mounts or service settings.
- **Activation and boot** need live verification. Check the [rollout](deployment.md#follow-a-deployment), then test the affected service or connection. For boot changes, verify the host returns with the intended kernel and mounts.

## Keep a recovery path

[Comin retention](../site/services/comin.nix) limits deployment history and boot entries. [Nix garbage collection](../site/common/nix.nix) reclaims store paths once no remaining roots reference them. A boot entry keeps a generation easy to select. A retained profile keeps its referenced files available. An old Git commit can describe a system whose build dependencies are no longer available locally.

Before a risky change, identify a working boot entry and a way to select it if SSH fails. A retained generation can restore the operating system without a rebuild. Application data and database migrations require their own recovery plan. See [local recovery](deployment.md#local-emergency-changes-without-git).
