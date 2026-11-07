# Deployment

## Sources and current scope

Edit the flake on the Mac and publish reviewed changes to `ssh://forgejo@jo.nom.cx/nix/nixfleet.git`. Q1RS is the first comin host. The Pi hosts and the Elo2 reference configuration are not switched to comin by this change. `/etc/nixos` on Q1RS is not comin's source of configuration; it is the old installation snapshot if it has not yet been moved aside.

The configuration enables comin only in `nixosConfigurations.wy-q1rs`. Its module and executable come from the same locked upstream input, using the existing stable Nixpkgs input. Existing Nixpkgs and Disko revisions are retained.

## Automatic deploy-key bootstrap

The `comin-ssh-key.service` oneshot runs before, and is required by, comin. It:

1. Creates `/var/lib/comin/ssh` with mode 0700.
2. Generates an Ed25519 private key only if it does not exist.
3. Preserves an existing private key and derives its public key.
4. Uses mode 0600 for the private key and 0644 for its public counterpart.
5. Fails instead of replacing an invalid or encrypted existing private key.

The private key remains on the host and is never included in Git or the Nix store. Public-key generation is repeated safely on boot; the private key is stable across service restarts and reboots. Normal Nix builds do not execute this bootstrap service. It runs when the configuration is activated on the host.

No Forgejo API token is needed for this initial process. After activation, read:

```sh
sudo cat /var/lib/comin/ssh/id_ed25519.pub
```

In Forgejo, open `nix/nixfleet` -> Settings -> Deploy Keys and register that public key as `comin@wy-q1rs`, with read access only. Until the key is authorized, comin's fetch attempts will fail; registering the key allows subsequent polls to work. If an appropriate private key already exists at the configured path, it is reused.

The Forgejo SSH host key is pinned in `modules/services/comin.nix` using the existing trusted `jo.nom.cx` entry on the Mac. A real server-key rotation requires an independently verified update of that public host key.

## First publication and activation

At the beginning of this setup the repository had no commits and the remote had no branches. Before GitOps can work, the complete prepared source must be committed and pushed to `main`, including the new hardware file and comin module. Review the staged and unstaged changes on the Mac before publishing. The setup work does not automatically commit or push on your behalf.

comin itself needs one initial deployment using the same build/test/switch workflow as the previous Q1RS configuration change. Its complete system must be built on an x86_64 Linux builder. After a successful build, activate the reviewed output once to install the service and generate the key. This bootstrap does not require a pre-existing Git checkout or a working deploy key.

After the public key is registered and `main` is published, validate repository access from Q1RS without using a personal SSH identity:

```sh
sudo env GIT_SSH_COMMAND='ssh -i /var/lib/comin/ssh/id_ed25519 -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes' \
  git ls-remote ssh://forgejo@jo.nom.cx/nix/nixfleet.git refs/heads/main
```

A commit ID for `refs/heads/main` is required. Successful authentication to an empty repository alone does not establish a usable deployment source.

## Polling and activation

- Poll interval: 30 seconds during testing.
- Main branch: `main`, operation `switch`.
- Testing branch: `testing-<hostname>`, operation `test`.
- Builds run automatically. The shared module defaults to manual deployment
  confirmation; Q1RS overrides this with `deployConfirmer.mode = "without"`.
- The exporter listens only on `127.0.0.1`; no firewall port is opened for it.
- Channel-based automatic upgrades remain disabled on Q1RS.

On Q1RS:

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

Protect `main` in Forgejo after its first publication: no force pushes, and use reviewed changes with appropriate checks. Testing branches also grant the ability to propose a running system configuration and need controlled write access.

## Pause, retention and recovery

```sh
sudo comin suspend
sudo comin status
sudo comin resume
```

Suspension stops new builds and deployments; it is not an interruption of an already-running deployment. For a complete service stop, use `sudo systemctl stop comin`; starting it again resumes the configured service. A service stop alone is not a persistent pause across reboot.

comin retains up to ten boot-entry deployments, ten successful deployments and twenty deployments overall, in addition to its handling of the running/booted systems. GRUB lists ten generations. The separate Q1RS generation-pruning timer is removed so that it cannot delete profiles managed by comin. The daily Nix garbage collection remains enabled and respects live store roots.

Keep `/var/lib/comin`, including its deploy key and state. Deleting it loses the key, deployment history and remembered main commit. Do not use state deletion to recover from a failed build. Diagnose the logs, suspend the agent, and repair the configuration through Git. Retain the tested serial-access USB recovery image and external installation export until GitOps recovery has also been exercised.

## Validation commands

From the Mac repository root, `path:` includes all source files even before they are added to Git:

```sh
nix flake check --all-systems --no-build --no-write-lock-file "path:$PWD"
```

On a matching Linux builder:

```sh
nix build "path:$PWD#nixosConfigurations.wy-q1rs.config.system.build.toplevel" --no-link
```

Evaluation on macOS does not prove Linux build success, activation, remote Git access or physical boot. Building or activating the system does not execute Disko's destructive partitioning script.

On 2026-11-07, the flake evaluation and full Q1RS system build succeeded. Local bootstrap lifecycle checks verified initial creation, private-key preservation, public-key recovery, file permissions and refusal to replace an invalid key. The bootstrap system built before the DNS fix is:

```text
/nix/store/1yjh69h7nflq3pqqw29cn3gyir3svbrk-nixos-system-wy-q1rs-26.05.20261031.fa13731
```

The operator registered the deploy key in Forgejo. Initial Git publication and an actual comin deployment still need verification before end-to-end GitOps is established. The local source additionally includes the per-link `nom.cx` DNSSEC exception verified at runtime with `resolvectl`; publishing and deploying that source makes the exception persistent.