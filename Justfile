# Show available commands.
[private]
default:
    @just --list

# Run a quoted shell command over SSH on all hosts or selected hostnames.
[positional-arguments]
exec command *targets:
    #!/usr/bin/env bash
    set -euo pipefail
    remote_command=$1
    shift
    hosts=$(nix --extra-experimental-features 'nix-command flakes' eval \
        --raw --no-update-lock-file "path:$PWD#nixosConfigurations" \
        --apply 'hosts: builtins.concatStringsSep "\n" (builtins.attrNames hosts)')
    targets=("$@")
    if [ "${#targets[@]}" -eq 0 ]; then
        while IFS= read -r host; do
            if [ -n "$host" ]; then
                targets+=("$host")
            fi
        done <<< "$hosts"
    fi
    for target in "${targets[@]}"; do
        case $'\n'"$hosts"$'\n' in
            *$'\n'"$target"$'\n'*) ;;
            *) printf 'Unknown flake host: %s\n' "$target" >&2; exit 2 ;;
        esac
    done
    pids=()
    for target in "${targets[@]}"; do
        (
            ssh -n -o BatchMode=yes -o ConnectTimeout=8 \
                -o ServerAliveInterval=5 -o ServerAliveCountMax=2 \
                "$target" "$remote_command" 2>&1 | sed "s/^/[$target] /"
        ) &
        pids+=("$!")
    done
    result=0
    for pid in "${pids[@]}"; do
        if ! wait "$pid"; then
            result=1
        fi
    done
    exit "$result"

# Trigger comin fetching on all hosts or selected hostnames.
[positional-arguments]
fetch *targets:
    @just exec 'sudo -n comin fetch' "$@"

# Show deployment progress towards a commit on every configured host.
[positional-arguments]
status revision="HEAD":
    @python3 scripts/status.py "$1"

# Update stable and unstable Nixpkgs inputs, then evaluate all hosts.
update:
    nix --extra-experimental-features 'nix-command flakes' flake update nixpkgs nixpkgs-unstable
    just eval

# Build the local configuration on a host and compare it with its running system.
[positional-arguments]
diff hostname ssh_target="":
    #!/usr/bin/env bash
    set -euo pipefail
    hostname=$1
    destination=${2:-$hostname}
    if [[ ! "$hostname" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || \
       [[ ! "$destination" =~ ^([a-zA-Z0-9_.-]+@)?[a-zA-Z0-9][a-zA-Z0-9_.-]*$ ]]; then
        echo 'Use a flake hostname and an SSH hostname or user@hostname.' >&2
        exit 2
    fi
    echo "Evaluating system derivation for $hostname locally"
    derivation=$(nix --extra-experimental-features 'nix-command flakes' eval \
        --raw --no-update-lock-file "path:$PWD#nixosConfigurations.$hostname.config.system.build.toplevel.drvPath")
    echo "Copying derivation and build dependencies to $destination"
    nix --extra-experimental-features 'nix-command flakes' copy --to "ssh://$destination" "$derivation"
    echo "Building candidate system on $destination"
    ssh "$destination" bash -s -- "$hostname" "$derivation" <<'REMOTE'
    set -euo pipefail
    comparison_dir=$(mktemp -d)
    trap 'rm -rf "$comparison_dir"' EXIT
    candidate=$(nix --extra-experimental-features 'nix-command flakes' build \
        --print-out-paths --out-link "$comparison_dir/result" "$2^out")
    running=$(readlink -f /run/current-system)
    echo "Diffing running system against candidate"
    printf '\nHost: %s\nRunning: %s\nCandidate: %s\n\n' "$1" "$running" "$candidate"
    nix --extra-experimental-features 'nix-command flakes' store diff-closures "$running" "$candidate"
    REMOTE

# Preview stable and unstable input updates without changing flake.lock.
diff-lock:
    #!/usr/bin/env bash
    set -euo pipefail
    preview_lock=$(mktemp)
    trap 'rm -f "$preview_lock"' EXIT
    nix --extra-experimental-features 'nix-command flakes' flake update nixpkgs nixpkgs-unstable --output-lock-file "$preview_lock"
    result=0
    git --no-pager diff --no-index -- flake.lock "$preview_lock" || result=$?
    if [ "$result" -gt 1 ]; then
        exit "$result"
    fi

# Evaluate the flake and build local checks; reuse cached results when available.
check:
    nix --extra-experimental-features 'nix-command flakes' flake check --print-build-logs --no-write-lock-file "path:$PWD"

# Rerun the script tests and ShellCheck, even when their result is cached.
test:
    nix --extra-experimental-features 'nix-command flakes' build --print-build-logs --no-link --no-write-lock-file --impure --expr \
      'let flake = builtins.getFlake ("path:" + toString ./.); in flake.checks.${builtins.currentSystem}.comin-reboot'
    nix --extra-experimental-features 'nix-command flakes' build --rebuild --print-build-logs --no-link --no-write-lock-file --impure --expr \
      'let flake = builtins.getFlake ("path:" + toString ./.); in flake.checks.${builtins.currentSystem}.comin-reboot'

# Evaluate all supported platforms without building or running tests.
eval:
    nix --extra-experimental-features 'nix-command flakes' flake check --all-systems --no-build --no-update-lock-file "path:$PWD"

# Show an evaluated config subtree as JSON, e.g. "config wy-q1rs services.comin".
[positional-arguments]
config hostname configtree:
    #!/usr/bin/env bash
    set -euo pipefail
    nix --extra-experimental-features 'nix-command flakes' eval --json --no-write-lock-file "path:$PWD#nixosConfigurations.$1.config.$2" | jq

# List declared options under a host's nixfleet or native NixOS namespace.
[positional-arguments]
options hostname namespace="nixfleet":
    @NIXFLEET_HOST="$1" NIXFLEET_OPTION="$2" \
      nix --extra-experimental-features 'nix-command flakes' eval --impure --no-update-lock-file --raw --file scripts/options.nix --apply 'q: q.options'

# Show one option's declaration, default and effective value as JSON.
[positional-arguments]
option hostname path:
    #!/usr/bin/env bash
    set -euo pipefail
    NIXFLEET_HOST="$1" NIXFLEET_OPTION="$2" \
      nix --extra-experimental-features 'nix-command flakes' eval --impure --no-update-lock-file --json --file scripts/options.nix --apply 'q: q.option' | jq

# List fleet hosts, architectures, NixOS releases and roles. Append --json for JSON.
[positional-arguments]
hosts format="":
    @python3 scripts/inventory.py hosts "$@"

# Inspect a host and its deployment policy. Append --json for JSON.
[positional-arguments]
host hostname format="":
    @python3 scripts/inventory.py host "$@"

# List available roles and the hosts using them. Append --json for JSON.
[positional-arguments]
roles format="":
    @python3 scripts/inventory.py roles "$@"

# Inspect a role, its declarations and options. Append --json for JSON.
[positional-arguments]
role name format="":
    @python3 scripts/inventory.py role "$@"

# List fleet services and enabled hosts. Append --json for JSON.
[positional-arguments]
services format="":
    @python3 scripts/inventory.py services "$@"

# Compare a configuration path across hosts. Append --json for JSON.
[positional-arguments]
compare configtree format="":
    @python3 scripts/inventory.py compare "$@"

# Show direct flake inputs, locked revisions and age. Append --json for JSON.
[positional-arguments]
inputs format="":
    @python3 scripts/inventory.py inputs "$@"

# Show declared incoming port allowances. Append --json for JSON.
[positional-arguments]
firewall hostname format="":
    @python3 scripts/inventory.py firewall "$@"

# List managed secret names and destinations. Append --json for JSON.
[positional-arguments]
secrets hostname format="":
    @python3 scripts/inventory.py secrets "$@"

# Show Disko devices and filesystem mounts. Append --json for JSON.
[positional-arguments]
disks hostname format="":
    @python3 scripts/inventory.py disks "$@"

# List configured system packages. Append --json for JSON.
[positional-arguments]
packages hostname format="":
    @python3 scripts/inventory.py packages "$@"
