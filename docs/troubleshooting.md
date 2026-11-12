# Troubleshooting comin

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

## Fetch is recent but the deployed commit stays old

The fetch timestamp records an attempt, not necessarily a successful Git fetch. Compare the selected commit with the repository's current branch and inspect the journal before assuming a build or deployment is stuck:

```sh
sudo comin status
sudo journalctl -u comin -n 80 --no-pager
resolvectl query git.example.org
```

A message such as `lookup git.example.org: no such host`, combined with `DNSSEC validation failed: missing-key`, means the host cannot resolve the Git server. The DNS correction in Git cannot deploy until this access is restored.

Inspect the DNS interface and its negative trust anchors:

```sh
resolvectl status
resolvectl nta enp1s0
```

For the internal `example.org` view, temporarily restore the interface exception, replacing `enp1s0` with the actual DNS interface. Include any other required existing per-link exceptions in the command:

```sh
sudo resolvectl nta enp1s0 example.org
sudo resolvectl flush-caches
resolvectl query git.example.org
sudo comin fetch
```

This runtime setting restores bootstrap access. The network profile supplies the persistent exception through the common per-network default after deployment. `DNSSECNegativeTrustAnchors=` is valid in networkd's `.network` files, not in the `[Resolve]` section of `resolved.conf`. See [network and DNSSEC configuration](network.md#dnssec-and-internal-domains).

## RPC connection refused after a switch

`comin status` connects to `/run/comin-grpc.sock`. A refused connection can be transient during an agent restart. If it persists, inspect the services and the switch before starting another deployment:

```sh
systemctl status comin.service comin-ssh-key.service --no-pager
sudo journalctl -u comin -u comin-ssh-key -n 80 --no-pager
systemctl list-jobs --no-pager
ps -eo pid,ppid,stat,args | grep '[s]witch-to-configuration'
readlink -f /run/current-system
readlink -f /nix/var/nix/profiles/system-profiles/comin
```

One failure pattern is that the journal stops at `stopping the following units: comin-ssh-key.service`, both services are inactive, and no switch process or systemd job remains. The comin profile already points to the prepared system while `/run/current-system` still points to the old one.

The bootstrap oneshot is required by comin. Stopping it propagates a stop to comin. If a configuration switch restarts that oneshot, it can terminate the agent and the switch subprocess that the agent itself launched. The resulting profile update alone does not mean activation completed.

### Complete the prepared activation outside comin

Use this procedure only after verifying the pattern above and confirming that the comin profile points to the intended, reviewed system generation. Do not run it alongside an active switch or blindly activate an arbitrary failed deployment.

Run directly from an independent administrative shell on the affected host:

```sh
sudo /nix/var/nix/profiles/system-profiles/comin/bin/switch-to-configuration switch
sudo systemctl start comin.service
systemctl is-active comin.service
readlink -f /run/current-system
sudo comin status
```

The first command activates the already-built system selected by comin's profile; it does not rebuild or create a normal `nixos-rebuild` profile generation. Running it outside comin keeps the repair alive if the bootstrap dependency stops the agent. Starting comin afterwards restores polling and deployment processing.

### Reconcile a stale running deployment record

After recovery, comin may fetch and build normally but still display the interrupted deployment as running. Its duplicate-deployment check can skip the same output path without completing the old record. Check the actual state first:

```sh
sudo comin status --json | jq '{
  activelyDeploying: .deployer.is_deploying,
  deploymentStatus: .deployer.deployment.status,
  commit: .deployer.deployment.generation.source.git.selected_commit_id,
  output: .deployer.deployment.generation.out_path
}'
readlink -f /run/current-system
readlink -f /nix/var/nix/profiles/system-profiles/comin
```

If no deployment is actively running, the selected output is the intended current system, and only the interrupted history record remains, submit that same deployment again:

```sh
sudo comin deployment submit-latest --operation switch
sudo comin status
```

This performs a real switch and records its result. It submits directly to the deployer, bypassing the normal confirmation step; verify the latest deployment before using it. A fetch alone does not force redeployment of an unchanged output.

### Prevent the bootstrap restart cycle

The shared comin module sets:

```nix
systemd.services.comin-ssh-key.restartIfChanged = false;
```

Both supported NixOS activation implementations inspect this setting in the new unit and skip automatic restarts caused by definition changes. The startup ordering, required dependency and invalid-key failure behavior remain in place. The bootstrap still runs at boot, and its updated script is used on the next explicit coordinated restart.

When rerunning bootstrap outside a deployment, restart both services together so the dependent agent is started again:

```sh
sudo systemctl restart comin-ssh-key.service comin.service
```

Existing private keys are retained. Publish the prevention change through Git so subsequent switches inherit this behavior.

## GitHub HTTP 504 during input updates

If `just update` or `just diff-lock` prints an HTML response followed by `HTTP error 504`, the HTTP endpoint used to fetch the input failed. The HTML is the server's error page, not Nix configuration output.

The Nixpkgs inputs can alternatively use native `git+https` URLs with `shallow=1` to avoid GitHub API and archive downloads. This fetches the selected branches directly through Git without downloading the full repository history. Exact revisions remain recorded in `flake.lock`.

Run `just diff-lock` to preview lockfile changes or `just update` to apply them and evaluate all hosts. Review, commit and push the updated lockfile to deploy through comin. A successful fetch or evaluation does not prove that the resulting systems build or activate successfully.

## Evaluation fails because the lockfile needs changes

If comin reports `cannot write modified lock file`, the committed `flake.lock` does not match the input definitions in `flake.nix`. Changing an input from `git+https` to `github:` also requires updating the lockfile, even when both URLs refer to the same repository revision. Comin evaluates a read-only Git revision and cannot repair that mismatch.

In the local checkout, reconcile the lockfile and validate before publishing:

```sh
nix --extra-experimental-features 'nix-command flakes' flake lock
just eval
git diff -- flake.lock
```

Review, commit and push the correction. `sudo comin fetch` can then trigger fetching the new commit. The last successfully activated system remains in use while evaluation fails.

`just eval` uses `--no-update-lock-file` to reject inconsistent locks. `--no-write-lock-file` alone allows Nix to resolve changed inputs in memory without saving them, so an evaluation using that flag can succeed even though the published Git revision fails in comin. Evaluation still does not prove build, activation or boot success.

## Verify recovery

```sh
sudo comin status
systemctl --failed --no-pager
resolvectl query git.example.org
```

Verify that the Deployer reports success for the intended commit and that the running system matches its output. Then open a new shell to inspect newly deployed aliases. Keep `/var/lib/comin` and its deployment history; deleting agent state is not part of this recovery procedure.
