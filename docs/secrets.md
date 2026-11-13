# Persistent secrets from OpenBao

OpenBao updates local files in the background. Services read those files without depending on OpenBao or its agent. Files survive agent restarts and host reboots; an unavailable OpenBao server leaves the last successfully rendered contents in place. This is intended for static KV-v2 secrets such as passwords and API keys.

Managed files live at `/var/lib/nixfleet/secrets/<name>`. Each declared destination is a symlink to that file, making its management visible with `ls -l` without adding a comment to the secret contents. During activation, an existing destination file is copied into central storage before it is replaced by the symlink. Existing central values are preserved. This preparation needs no connection to OpenBao.

The module runs `pkgs.openbao` through a native NixOS systemd service. Its unit is `nixfleet-secrets.service` and is enabled on every fleet node, including nodes with no declared secrets. Without templates, the agent keeps its login token in a root-only runtime file under `/run/nixfleet-secrets`. There are no user services, consumer dependencies or automatic consumer restarts.

## Declare a file

Store the complete file contents in the OpenBao field `value`, then declare its API path and destination:

```nix
nixfleet.services.secrets = {
  enable = true;
  address = "https://bao.example.org";
  secrets.api-token = {
    path = "kv/data/nixfleet/shared/api-token";
    destination = "/var/lib/myservice/token";
  };
};
```

The default template is `{{ .value }}`. It writes the value unchanged, including its existing whitespace, without appending a newline. Templates are [Consul Templates](https://openbao.org/docs/agent-and-proxy/agent/template/) evaluated with the KV-v2 data fields as their context. To compose a file from fields, override `template`:

```nix
nixfleet.services.secrets.secrets.database = {
  path = "kv/data/nixfleet/hosts/example/database";
  destination = "/var/lib/myservice/database.conf";
  template = ''
    username={{ .username }}
    password={{ .password }}
  '';
};
```

Use the escaping required by the target file format. Missing fields accessed as `.field` fail rendering rather than replacing the destination with `<no value>`. The agent retries failed requests and renders, and replaces the central files atomically on successful changes. The consumer symlinks remain unchanged. It does not keep backup copies.

Secret names must start with a letter or digit and contain only letters, digits, dots, underscores or hyphens. Destinations must be outside central secret storage and must not also be managed through `environment.etc`. Use persistent consumer paths, normally under `/etc` or `/var/lib`, so their symlinks survive reboots. Central directories have mode `0711`: consumers can traverse them, while each file's owner, group and mode control access to its contents. Prepare consumer directories with suitable traversal permissions for non-root services.

## Raspberry WLAN

The Raspberry network profile adds this declaration on both Pis:

```nix
nixfleet.services.secrets = {
  secrets.huuskontor = {
    path = "kv/data/nixfleet/shared/huuskontor";
    destination = "/etc/wireless-secrets.conf";
    template = "psk={{ .psk }}\n";
  };
};
```

The OpenBao UI path is `kv/nixfleet/shared/huuskontor`; the API path adds `/data/` for KV v2. Its `psk` field becomes the line `psk=<password>` consumed by the existing `ext:psk` WLAN configuration. The central file is root-owned with mode `0600`, and the consumer path shows its origin:

```text
/etc/wireless-secrets.conf -> /var/lib/nixfleet/secrets/huuskontor
```

Keep the existing WLAN file during enrollment. A new host needs its first secret file before using WLAN, either provisioned directly or fetched while connected over Ethernet. WLAN never waits for the agent. Updating the file does not automatically reconnect WLAN; apply changed WLAN credentials during maintenance.

## Provision the host identity

The agent authenticates using [AppRole](https://openbao.org/docs/agent-and-proxy/autoauth/methods/approle/). Each host gets its own role and persistent identity files. Configure OpenBao separately using an authorized administrator account. Enable the AppRole auth mount once if it does not already exist:

```sh
export BAO_ADDR=https://bao.example.org
bao auth enable approle
```

For the shared WLAN secret, create a read-only policy:

```sh
bao policy write nixfleet-huuskontor - <<'EOF'
path "kv/data/nixfleet/shared/huuskontor" {
  capabilities = ["read"]
}
EOF
```

Create one role per host, substituting the hostname below. The reusable secret ID permits unattended reauthentication after a restart; protect and revoke it as a host credential. Periodic tokens are renewed by the agent, and a new login remains possible after a longer outage:

```sh
bao write auth/approle/role/nixfleet-raspi-u5mi \
  token_policies=nixfleet-huuskontor \
  token_period=24h secret_id_ttl=0 secret_id_num_uses=0
```

On the target host, prepare a root-only directory and files:

```sh
sudo install -d -m 0700 /var/lib/nixfleet-secrets
sudo install -m 0600 /dev/null /var/lib/nixfleet-secrets/role-id
sudo install -m 0600 /dev/null /var/lib/nixfleet-secrets/secret-id
```

From the administrator machine, transfer the identity without printing it to the terminal:

```sh
bao read -field=role_id auth/approle/role/nixfleet-raspi-u5mi/role-id \
  | ssh raspi-u5mi 'sudo tee /var/lib/nixfleet-secrets/role-id >/dev/null'
bao write -f -field=secret_id auth/approle/role/nixfleet-raspi-u5mi/secret-id \
  | ssh raspi-u5mi 'sudo tee /var/lib/nixfleet-secrets/secret-id >/dev/null'
```

Repeat with a separate role for every fleet node. Nodes without declared secrets need no KV read permissions; give them only the default policy for token renewal. Until identity files are provisioned, the running agent reports authentication errors and retries. Keep these files outside Git and the Nix store. When adding other secrets, extend only the relevant host policies. The module neither configures OpenBao nor creates host identities.

## Operate

After deploying the configuration and provisioning the identity, restart the agent and inspect its log:

```sh
sudo systemctl restart nixfleet-secrets
sudo journalctl -u nixfleet-secrets -n 50 --no-pager
ls -l /etc/wireless-secrets.conf
sudo stat -Lc '%U:%G %a %n' /etc/wireless-secrets.conf
```

Static secrets are checked every three minutes by default. Existing central file modes and owners are repaired during activation and when the agent starts, including when OpenBao is offline. Secret files, consumer symlinks and host identity files persist when the service is disabled or declarations are removed; remove obsolete files explicitly. Revoking OpenBao access stops future retrieval but does not erase copies already stored on the host.

The agent and its `preStart` commands log to the unit journal. File adoption and symlink preparation run during NixOS activation. Their output is both printed in the deployment output and forwarded directly to journald with `UNIT=nixfleet-secrets.service`, so `journalctl -u nixfleet-secrets` includes it alongside agent logs. Preparation logs contain paths and status messages, never secret values. The original preparation exit status is preserved. No separate syslog daemon is needed. If journald is not available yet during early boot, forwarding falls back to the activation output without blocking preparation; those messages are not buffered for later journal delivery.

## Options

All options are under `nixfleet.services.secrets`.

| Option | Default | Meaning |
| --- | --- | --- |
| `enable` | `true` on all nodes | Run the agent, also with an empty secret list. |
| `address` | Fleet OpenBao address in the module | OpenBao HTTPS endpoint. |
| `roleIdFile` | `/var/lib/nixfleet-secrets/role-id` | Absolute runtime path to the AppRole role ID. |
| `secretIdFile` | `/var/lib/nixfleet-secrets/secret-id` | Absolute runtime path to the reusable AppRole secret ID. |
| `interval` | `3m` | Static KV-v2 polling interval. |
| `secrets.<name>.path` | Required | KV-v2 API path including `/data/`. |
| `secrets.<name>.destination` | Required | Unique absolute consumer symlink pointing to `/var/lib/nixfleet/secrets/<name>`. |
| `secrets.<name>.template` | `{{ .value }}` | File contents as a template over the secret's fields. |
| `secrets.<name>.owner` | `root` | File owner. |
| `secrets.<name>.group` | `root` | File group. |
| `secrets.<name>.mode` | `0600` | Four-digit octal file permissions. |

Set `nixfleet.services.secrets.enable = false` to disable the updater on a Raspberry while preserving its existing WLAN file.
