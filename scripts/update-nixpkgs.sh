#!/usr/bin/env bash
set -euo pipefail

nix_flags=(--extra-experimental-features 'nix-command flakes')
nix "${nix_flags[@]}" flake update nixpkgs nixpkgs-unstable

# Resolve the root input names because dependencies can have their own nixpkgs node.
# Keep the Pi base and every other input identical to the checked-out revision.
git show HEAD:flake.lock | jq -e -s '
  def fixed_inputs:
    .nodes[.root].inputs as $inputs
    | del(.nodes[$inputs.nixpkgs].locked, .nodes[$inputs["nixpkgs-unstable"]].locked);
  (.[0] | fixed_inputs) == (.[1] | fixed_inputs)
    or error("Unexpected flake.lock change outside stable and unstable Nixpkgs")
' - flake.lock >/dev/null

# Evaluate one system per architecture, including the OpenSearch server on x86_64.
for host in wy-q1rs raspi-u5mi; do
  echo "Evaluating $host"
  nix "${nix_flags[@]}" eval --no-update-lock-file \
    "path:$PWD#nixosConfigurations.$host.config.system.build.toplevel.drvPath"
done
