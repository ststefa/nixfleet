# Persistent secrets from OpenBao

<!-- TOC -->

- [Declare a file](#declare-a-file)
- [Raspberry WLAN](#raspberry-wlan)
- [Provision the host identity](#provision-the-host-identity)
- [Operate](#operate)
- [Options](#options)

<!-- /TOC -->

OpenBao updates local files in the background. Services read those files without depending on OpenBao or its agent. Files survive agent restarts and host reboots; an unavailable OpenBao server leaves the last successfully rendered contents in place. This is intended for static KV-v2 secrets such as passwords and API keys.

Managed files live at `/var/lib/nixfleet/secrets/<name>`. Each declared destination is a symlink to that file, making its management visible with `ls -l` without adding a comment to the secret contents. During activation, an existing destination file is copied into central storage before it is replaced by the symlink. Existing central values are preserved. This preparation needs no connection to OpenBao.

The module runs `pkgs.openbao` through a native NixOS systemd service. Its unit is `nixfleet-secrets.service` and is enabled on every fleet node, including nodes with no declared secrets. Activation prepares `/var/lib/nixfleet/` and its `secrets/` subdirectory on every node. The unit checks both identity files with `ConditionFileNotEmpty=`. Until both contain data, systemd skips the start and the service stays inactive. The `nixfleet-secrets.path` unit watches both files through filesystem notifications and requests a start when they change, automatically starting the agent after identity provisioning. An already running agent continues running. There are no user services, consumer dependencies or automatic consumer restarts.

The service sets `RuntimeDirectory=nixfleet-secrets`. On service startup, systemd creates `/run/nixfleet-secrets/` with mode `0700` for temporary runtime data. On nodes with no declared secrets, the agent writes its login token to `/run/nixfleet-secrets/token` because auto-auth requires a token sink when there are no templates. This directory is removed when the service stops and is recreated on its next start. Persistent AppRole credentials and rendered secret files live under `/var/lib/nixfleet/`.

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

`site/common/wireless.nix` adds this declaration when wireless is enabled. Both Pis select the Raspberry profile, which enables wireless.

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

The shared fleet policy is named `nixfleet-read`. It grants read access to all KV-v2 secrets below `nixfleet/`, including the shared WLAN secret:

```sh
bao policy write nixfleet-read - <<'EOF'
# Hosts authenticated through AppRole receive this policy.
path "kv/data/nixfleet/*" {
  capabilities = ["read"]
}
EOF
```

Create one role per host named `nixfleet-<hostname>` and attach `nixfleet-read`. For `raspi-u5mi`, the role is `nixfleet-raspi-u5mi`. The reusable secret ID permits unattended reauthentication after a restart. Protect and revoke it as a host credential. Periodic tokens are renewed by the agent, and a new login remains possible after a longer outage.

Optionally restrict login source networks using `secret_id_bound_cidrs` and bind each issued token to its login source IP using `token_strictly_bind_ip`. The following example enables both. Replace `192.168.0.0/16` with the allowed source network as seen by OpenBao, accounting for NAT and reverse proxies. Multiple CIDRs can be supplied as a quoted, comma-separated string. See the [AppRole API reference](https://openbao.org/docs/api/auth/approle/#createupdate-approle).

```sh
HOST=raspi-5zhd
bao write auth/approle/role/nixfleet-${HOST} \
  token_policies=nixfleet-read \
  token_period=24h secret_id_ttl=0 secret_id_num_uses=0 \
  secret_id_bound_cidrs="192.168.0.0/16" \
  token_strictly_bind_ip=true
```

For a role without IP restrictions, omit `secret_id_bound_cidrs`, `token_bound_cidrs` and `token_strictly_bind_ip` when creating it. A token bound to the login IP is rejected after that source IP changes, requiring a new login.

Activation creates the shared state directory with mode `0711`, allowing non-root services to traverse the path to their managed secret files. On the target host, prepare root-only identity files. For provisioning before the first activation, the first command also creates the directory:

```sh
sudo install -m 0600 /dev/null /var/lib/nixfleet/role-id
sudo install -m 0600 /dev/null /var/lib/nixfleet/secret-id
```

From the administrator machine, transfer the identity without printing it to the terminal:

```sh
HOST=raspi-5zhd
bao read -field=role_id auth/approle/role/nixfleet-${HOST}/role-id \
  | ssh ${HOST} 'sudo tee /var/lib/nixfleet/role-id >/dev/null'
bao write -f -field=secret_id auth/approle/role/nixfleet-${HOST}/secret-id \
  | ssh ${HOST} 'sudo tee /var/lib/nixfleet/secret-id >/dev/null'
```

Repeat with a separate `nixfleet-<hostname>` role and identity for every fleet node, using the shared `nixfleet-read` policy. This includes nodes without currently declared secrets. After writing both identity files, filesystem notifications trigger the agent's start. Keep these files outside Git and the Nix store. New secrets below `kv/data/nixfleet/` are covered by the existing policy. The module neither configures OpenBao nor creates host identities.

## Operate

After deploying the configuration and provisioning the identity, inspect the service and its log. The path unit starts the agent automatically when both identity files have been written. Use `sudo systemctl start nixfleet-secrets` for a manual attempt, or `restart` when replacing identity files for an already running agent:

```sh
sudo systemctl status nixfleet-secrets nixfleet-secrets.path --no-pager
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
| `enable` | `true` from site policy, `false` standalone | Run the agent, also with an empty secret list. |
| `address` | Required, supplied by `site/services/secrets.nix` | OpenBao HTTPS endpoint. |
| `roleIdFile` | `/var/lib/nixfleet/role-id` | Absolute runtime path to the AppRole role ID. |
| `secretIdFile` | `/var/lib/nixfleet/secret-id` | Absolute runtime path to the reusable AppRole secret ID. |
| `interval` | `3m` | Static KV-v2 polling interval. |
| `secrets.<name>.path` | Required | KV-v2 API path including `/data/`. |
| `secrets.<name>.destination` | Required | Unique absolute consumer symlink pointing to `/var/lib/nixfleet/secrets/<name>`. |
| `secrets.<name>.template` | `{{ .value }}` | File contents as a template over the secret's fields. |
| `secrets.<name>.owner` | `root` | File owner. |
| `secrets.<name>.group` | `root` | File group. |
| `secrets.<name>.mode` | `0600` | Four-digit octal file permissions. |

Set `nixfleet.services.secrets.enable = false` to disable the updater and its path watcher on a Raspberry while preserving its existing WLAN file. For a temporary manual stop, stop both units with `sudo systemctl stop nixfleet-secrets.path nixfleet-secrets.service`.
