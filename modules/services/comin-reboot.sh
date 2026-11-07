# shellcheck shell=bash
set -euo pipefail

# The post-deployment hook runs before comin publishes its final idle state.
remaining=${COMIN_REBOOT_WAIT_SECONDS:-60}
while true; do
  if status=$(comin status --json) &&
    jq -e '.deployer.is_deploying == false' >/dev/null <<< "$status"; then
    break
  fi
  if ((remaining <= 0)); then
    echo "comin is unavailable or still deploying; skipping reboot."
    exit 0
  fi
  sleep 1
  remaining=$((remaining - 1))
done

if ! jq -e '
  .is_suspended == false and
  .deployer.is_suspended == false and
  .deployer.generation_to_deploy == null and
  .deployer.deployment.status == "done" and
  .deployer.deployment.error_msg == "" and
  (.deployer.deployment.operation == "switch" or .deployer.deployment.operation == "boot")
' >/dev/null <<< "$status"; then
  echo "No successful boot deployment requiring a reboot, or comin is paused."
  exit 0
fi

deployed=$(jq -er '.deployer.deployment.generation.out_path | select(type == "string" and startswith("/nix/store/"))' <<< "$status")
operation=$(jq -r '.deployer.deployment.operation' <<< "$status")
profile=$(readlink -e /nix/var/nix/profiles/system-profiles/comin) || exit 0
current=$(readlink -e /run/current-system) || exit 0
booted=$(readlink -e /run/booted-system) || exit 0

# Do not reboot into a different boot profile or discard a manually tested system.
if [[ "$profile" != "$deployed" || "$booted" == "$deployed" ]]; then
  echo "Boot profile differs from the deployment, or deployment is already booted; skipping reboot."
  exit 0
fi
if [[ "$operation" == switch ]]; then
  [[ "$current" == "$deployed" ]] || exit 0
  current_kernel=$(readlink -e "$deployed/kernel") || exit 0
  booted_kernel=$(readlink -e /run/booted-system/kernel) || exit 0
  [[ "$current_kernel" != "$booted_kernel" ]] || exit 0
else
  [[ "$current" == "$booted" || "$current" == "$deployed" ]] || exit 0
fi

echo "Rebooting for successful comin $operation deployment: $deployed"
systemctl --no-block reboot
