# Troubleshooting deployments

Start with `git fetch origin` and `just status origin/main`. On the affected host, compare `sudo comin status` with `sudo journalctl -u comin -n 80`. Identify whether the host failed to fetch, build or activate.

## The expected commit is missing

Check the target revision first. `waiting for commit` can also mean the host has advanced beyond the local checkout. A recent fetch alone says nothing about whether activation succeeded.

For fetch errors, verify [DNS](network.md#dns-and-dhcp), the trusted Git server key and the host's read-only deploy key. After fixing access, `sudo comin fetch` can start a deployment.

## Evaluation or activation fails

The right recovery depends on whether the host failed while evaluating the configuration or while activating it. Start with the reported failure and check the corresponding cause below.

- If the lockfile needs changes, reconcile `flake.nix` and `flake.lock` in the checkout with `nix flake lock`. Review the diff, run `just eval` and publish them together.
- For repeated GitHub gateway errors, check input availability before changing the pins. The [flake](../flake.nix) includes an alternative Git transport.
- If user activation fails just after SSH logout, check whether logind stopped the user manager during the switch. The [site delay](../site/services/logind.nix) reduces this race. A changed delay takes effect after logind restarts or the host reboots.

## RPC connection refused after a switch

A short interruption can occur while Comin restarts. If it persists, check `systemctl status comin comin-ssh-key` and the journal. Make sure no activation is still running before attempting recovery.

Compare `readlink -f /run/current-system` with `readlink -f /nix/var/nix/profiles/system-profiles/comin`. An interrupted switch can leave the profile pointing at a prepared generation while the previous system still runs.

Verify the intended generation before any manual activation. Follow the [recovery procedure](deployment.md#local-emergency-changes-without-git) if the state is uncertain. After recovery, check the deployed revision, running system and [boot status](deployment.md#automatic-reboots) separately.
