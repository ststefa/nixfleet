# Persistent secrets from OpenBao

Services read local files. The OpenBao agent refreshes them in the background, so a reboot or an OpenBao outage leaves the last successful values available. This model suits static KV-v2 credentials. A service still needs its first valid file before it can work.

## Declare a file

A secret declaration connects an OpenBao field to a persistent local file consumed by a service. The secret value itself stays outside the host configuration.

Put the complete file contents in the OpenBao field `value`. In the host configuration, declare only the API path and the destination.

```nix
nixfleet.services.secrets.secrets.api-token = {
  path = "kv/data/nixfleet/shared/api-token";
  destination = "/var/lib/myservice/token";
};
```

KV-v2 API paths include `/data/`. Use a template only when a consumer needs a file assembled from multiple fields. Set ownership and permissions for that consumer. See the [module](../modules/services/secrets.nix) and [host example](../hosts/example/configuration.nix).

Activation preserves an existing destination when first adopting it and links the destination to persistent storage under `/var/lib/nixfleet/secrets/`. Review existing files before handing them over.

## Provision the host identity

Create a separate [AppRole](https://openbao.org/docs/agent-and-proxy/autoauth/methods/approle/) for each host outside Nix. The shared `nixfleet-read` policy allows reads across the entire fleet subtree. Separate login credentials alone do not restrict access to a single host's secrets.

For a new host, use an authenticated `bao` CLI on the administrator workstation. Verify `BAO_ADDR`, the AppRole mount and the existing policy first. The example uses the site's shared policy and a reusable SecretID so the agent can log in again after reboot. Use a narrower policy if the host should only read selected paths. Check the [AppRole settings](https://openbao.org/docs/api/auth/approle/) before choosing credential lifetimes.

```sh
host=my-host
role="nixfleet-$host"
bao policy read nixfleet-read
bao list auth/approle/role
```

Create the role only if absent. For an existing role, review its settings before issuing credentials.

```sh
bao write "auth/approle/role/$role" token_policies=nixfleet-read   token_period=24h secret_id_ttl=0 secret_id_num_uses=0
```

After the first activation, verify SSH access as the configured administrator and check that the host has no existing identity. From the same workstation shell, stream the values through SSH with tracing disabled. The host writes root-only files. Keep these values outside Git, the Nix store and terminal logs.

```sh
set +x
set -o pipefail
target="admin@$host"
bao read -field=role_id "auth/approle/role/$role/role-id" |
  ssh "$target" 'sudo -n sh -c "umask 077; set -C; cat > /var/lib/nixfleet/role-id"' &&
bao write -f -field=secret_id "auth/approle/role/$role/secret-id" |
  ssh "$target" 'sudo -n sh -c "umask 077; set -C; cat > /var/lib/nixfleet/secret-id"'
```

The commands refuse to overwrite existing files. If provisioning fails, check for empty files and resolve the failure before retrying. The agent starts once both files contain data. Restart it after replacing an active identity.

## Verify and rotate

Secret delivery and rotation involve both the local file and its consuming service. Verify each part without exposing the secret value.

Check `systemctl status nixfleet-secrets` and `journalctl -u nixfleet-secrets`. Verify the destination and permissions without printing the secret. Reload or restart consumers that only read credentials at startup.

Revoking access stops future updates. Removing a declaration or disabling the agent leaves local copies in place. Rotate exposed credentials and remove obsolete files explicitly.

## Wi-Fi enrollment

Keep working Wi-Fi credentials during enrollment or use Ethernet for the first retrieval. Check [wireless policy](../site/common/wireless.nix) before rotating the key. Updating the file does not reconnect the interface. Arrange alternative access before reconnecting.
