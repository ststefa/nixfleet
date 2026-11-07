# Show available commands.
[private]
default:
    @just --list

# Evaluate the flake and run its checks for the current platform.
check:
    nix --extra-experimental-features 'nix-command flakes' flake check --print-build-logs --no-write-lock-file "path:$PWD"

# Always rerun the isolated reboot tests and ShellCheck, showing their output.
test:
    nix --extra-experimental-features 'nix-command flakes' build --rebuild --print-build-logs --no-link --no-write-lock-file --impure --expr \
      'let flake = builtins.getFlake ("path:" + toString ./.); in flake.checks.${builtins.currentSystem}.comin-reboot'

# Evaluate all supported platforms without building or running tests.
eval:
    nix --extra-experimental-features 'nix-command flakes' flake check --all-systems --no-build --no-write-lock-file "path:$PWD"

# Show an evaluated config subtree as JSON, e.g. "config wy-q1rs services.comin".
[positional-arguments]
config hostname configtree:
    #!/usr/bin/env bash
    set -euo pipefail
    nix --extra-experimental-features 'nix-command flakes' eval --json --no-write-lock-file "path:$PWD#nixosConfigurations.$1.config.$2" | jq
