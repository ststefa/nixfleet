# OpenSearch logging

The server role runs native OpenSearch, OpenSearch Dashboards and one Vector aggregator. The client role forwards the local journal. Debian clients will be managed separately by Puppet and use the same Vector interface; no Puppet resources belong in this repository.

Date display is managed in `site/roles/opensearch.nix` through native Dashboards `uiSettings.overrides`: `dateFormat` is `DD.MM.YYYY HH:mm:ss.SSS`, `dateNanosFormat` uses nine fractional digits, and `dateFormat:dow` is `Monday`. These site settings apply to all tenants and are read-only in Advanced settings. The time zone continues to follow the browser.

## Assign roles

```nix
# Q1RS already imports hosts/wy-q1rs/logging.nix.
nixfleet.roles.opensearch.server.enable = true;
```

```nix
# Add to another fleet host to forward its journal.
nixfleet.roles.opensearch.client = {
  enable = true;
  endpoint = "osd.heldenzeit.net:6000";
};
```

The server collects its own journal directly; do not enable both roles on one host. The client defaults to `osd.heldenzeit.net:6000` and a 1 GiB persistent buffer under `/var/lib/vector`. Elo2 enables the client role; Q1RS enables the server role. These assignments live in host files, while the generic role checks in `modules/roles/opensearch/tests/default.nix` use independent test configurations. The roles use the stable input's Vector version, also on the older Pi hosts, so the native Vector protocol stays aligned. A matching journalctl reads across boots and resumes from the persistent cursor. Journal storage is persistent; retention and rate limits still determine which unread messages survive an outage. The first run reads the retained journal, including earlier boots. The logging services themselves are excluded to avoid recursive error ingestion.

The server defaults are 4 GiB JVM heap, `/data/opensearch`, `/data/vector`, 90 days of retention, a 4 GiB disk buffer per output, Vector on TCP 6000 and Syslog on TCP/UDP 514. Data-consuming units require their mounts. The firewall opens the ingestion ports; the trusted internal network must provide source isolation. Transport to the aggregator is plaintext with no client authentication, as intended for this deployment. UDP Syslog has no delivery guarantees; TCP Syslog also has no application-level acknowledgements.

The OpenSearch backend listens only on loopback port 9200. Its Security plugin requires internal TLS; the role creates a persistent local CA and node/admin certificates automatically. These certificates are separate from the Certbot certificate used by browsers. Internal node/admin certificates renew during the bootstrap before OpenSearch starts when less than 30 days remain; the local CA has a ten-year lifetime. Back up `/var/lib/opensearch-pki` and plan CA replacement before expiry.

## HTTPS without a reverse proxy

Q1RS serves Dashboards directly at `https://osd.heldenzeit.net` on port 443, with native TLS and the OpenSearch Security plugin. There is no Apache or Nginx dependency. Split-horizon DNS resolves `osd.heldenzeit.net` to Q1RS. Dashboards uses HTTPS on port 443, and Vector clients send logs to the same DNS name on TCP port 6000.

Certbot on apume copies these files as `rsq1`:

```text
/var/lib/opensearch-dashboards/tls/fullchain.pem
/var/lib/opensearch-dashboards/tls/privkey.pem
```

NixOS prepares the TLS directory with owner `rsq1`, group `opensearch-dashboards` and mode `2750`. The setgid bit makes newly uploaded files inherit the service group. The parent directory permits traversal without listing its contents. The role keeps backend passwords and OIDC files private to the service. Q1RS explicitly authorizes the public SSH key from root on apume for `rsq1`; the existing wheel sudo policy allows the service restart.

Use this sequence in the Certbot deploy hook, with `$RENEWED_LINEAGE` supplied by Certbot. Configure the SSH host key normally on apume. The two files must come from the same renewal; restart only after both copies and permission changes succeed.

```sh
scp "$RENEWED_LINEAGE/fullchain.pem" rsq1@wy-q1rs:/var/lib/opensearch-dashboards/tls/fullchain.pem
scp "$RENEWED_LINEAGE/privkey.pem" rsq1@wy-q1rs:/var/lib/opensearch-dashboards/tls/privkey.pem
ssh rsq1@wy-q1rs 'chmod 640 /var/lib/opensearch-dashboards/tls/fullchain.pem /var/lib/opensearch-dashboards/tls/privkey.pem && sudo systemctl restart opensearch-dashboards'
```

Run the hook once after the initial NixOS activation has created the account/group, authorized key and directories. Certificate renewal requires a Dashboards restart. The hook is managed by Puppet on apume; changes to that repository are separate from this implementation.

## Configure OpenBao manually

The OIDC key, profile scope, assignment, client and provider are named `opensearch`. The existing `groups` scope supplies the group names. The authorization groups are `osd_admin`, `osd_user` and `osd_guest`. Only assigned members may log in. The `groups` token claim maps these groups to OpenSearch roles; no broad permission is granted merely because a user has authenticated. OpenSearch Dashboards never creates OpenBao groups automatically.

Run the following with an authorized OpenBao administrator token. These are initial setup commands; inspect existing objects before rerunning or changing group membership. Obtain the intended administrator's entity UUID from the OpenBao UI or `bao read identity/entity/name/<entity-name>`. Additional entity UUIDs can be comma-separated. Do not enable shell tracing when handling the client credentials.

```sh
export BAO_ADDR=https://bao.heldenzeit.net
OPENSEARCH_ADMIN_ENTITY_ID='<administrator entity UUID>'

OPENSEARCH_ADMIN_GROUP_ID=$(bao write -format=json identity/group \
  name=osd_admin type=internal \
  member_entity_ids="$OPENSEARCH_ADMIN_ENTITY_ID" | jq -r '.data.id')
OPENSEARCH_USER_GROUP_ID=$(bao write -format=json identity/group \
  name=osd_user type=internal | jq -r '.data.id')
OPENSEARCH_GUEST_GROUP_ID=$(bao write -format=json identity/group \
  name=osd_guest type=internal | jq -r '.data.id')

bao write identity/oidc/key/opensearch \
  algorithm=RS256 allowed_client_ids='*' \
  rotation_period=24h verification_ttl=24h

bao write identity/oidc/scope/opensearch \
  description='OpenSearch profile information' \
  template='{"preferred_username": {{identity.entity.metadata.username}}, "name": {{identity.entity.metadata.full_name}}, "email": {{identity.entity.metadata.email}}}'

# Reuse this shared scope if it already exists; create only when absent.
bao write identity/oidc/scope/groups \
  description='Identity group names' \
  template='{"groups": {{identity.entity.groups.names}}}'

bao write identity/oidc/assignment/opensearch \
  group_ids="$OPENSEARCH_ADMIN_GROUP_ID,$OPENSEARCH_USER_GROUP_ID,$OPENSEARCH_GUEST_GROUP_ID"

bao write identity/oidc/client/opensearch \
  client_type=confidential key=opensearch assignments=opensearch \
  redirect_uris='https://osd.heldenzeit.net/auth/openid/login' \
  id_token_ttl=24h access_token_ttl=24h

umask 077
OPENSEARCH_CLIENT_FILE=$(mktemp)
bao read -format=json identity/oidc/client/opensearch > "$OPENSEARCH_CLIENT_FILE"
OPENSEARCH_CLIENT_ID=$(jq -r '.data.client_id' "$OPENSEARCH_CLIENT_FILE")

bao write identity/oidc/key/opensearch \
  algorithm=RS256 allowed_client_ids="$OPENSEARCH_CLIENT_ID" \
  rotation_period=24h verification_ttl=24h
bao write identity/oidc/provider/opensearch \
  allowed_client_ids="$OPENSEARCH_CLIENT_ID" scopes_supported=groups,opensearch

jq '{client_id: .data.client_id, client_secret: .data.client_secret}' \
  "$OPENSEARCH_CLIENT_FILE" | bao kv put kv/nixfleet/hosts/wy-q1rs/opensearch -
rm -f "$OPENSEARCH_CLIENT_FILE"
unset OPENSEARCH_CLIENT_FILE OPENSEARCH_CLIENT_ID
```

If the three groups already exist, reuse their IDs instead of creating them again. For example, `bao read -field=id identity/group/name/osd_admin` returns the existing administrator group UUID. Check that the intended user's entity is a member and that all three group UUIDs appear in the `opensearch` assignment.

The site defaults set the Dashboards session TTL to eight hours (28,800,000 milliseconds) using `lib.mkDefault` in `site/roles/opensearch.nix`. Hosts can override it with a normal assignment, for example:

```nix
services.opensearch-dashboards.settings.opensearch_security.session.ttl = 12 * 60 * 60 * 1000;
```

The existing OpenBao OIDC client has 24-hour ID and access tokens, so no client update is needed for the eight-hour session TTL. These token lifetimes are independent of the OpenBao login token's default TTL. Sign out of Dashboards and sign in again after deployment to start a new session.

The client's backend-generated ID is not the literal name `opensearch`. Q1RS reads both the generated ID and the secret from KV through the existing persistent secrets agent. They are never embedded in the Nix store. The existing `nixfleet-read` policy covers this KV path. The two consumer paths are `/var/lib/opensearch-dashboards/oidc/client-id` and `/var/lib/opensearch-dashboards/oidc/client-secret`.

Verify discovery without credentials:

```sh
curl -fsS https://bao.heldenzeit.net/v1/identity/oidc/provider/opensearch/.well-known/openid-configuration | jq '{issuer, authorization_endpoint, token_endpoint, jwks_uri}'
```

Discovery must advertise an HTTPS issuer reachable from Q1RS and users' browsers. The plugin uses authorization-code flow with `client_secret_post`, supported by OpenBao. Its callback is exactly `/auth/openid/login`, not `/auth/oidc/callback`. The requested scopes are `openid groups opensearch`: `groups` provides authorization groups and `opensearch` provides profile metadata. OpenSearch verifies the token audience against the client ID and uses `preferred_username` as the OpenSearch username, configured through `nixfleet.roles.opensearch.server.oidc.subjectKey` in `site/roles/opensearch.nix`. The neutral role defaults to `sub`. OpenBao must supply a nonempty, unique `identity.entity.metadata.username` for each user. Changing this claim changes the OpenSearch identity and its private tenant; shared global-tenant objects remain available. Sign out and sign in again after changing the claim. Group claims are checked against the explicit role mappings. Members of `osd_user` can search logs and save visualizations in the global tenant; `osd_admin` gets `all_access`; `osd_guest` gets read permissions and the Dashboards read-only mode. The OpenSearch OIDC domain explicitly trusts the pinned public CA bundle for its HTTPS connection to OpenBao.

After the agent has rendered both OIDC files and the hook has installed the certificate, run on Q1RS:

```sh
sudo systemctl restart opensearch-config
sudo systemctl restart vector opensearch-dashboards
sudo systemctl status opensearch opensearch-config vector opensearch-dashboards --no-pager
```

On the first deployment, `opensearch-config` cannot initialize OIDC until the client ID file exists, and Dashboards cannot start until its secret and certificate exist. The services do not depend on a continuously available secrets agent. Later OIDC client-ID changes require rerunning `opensearch-config`; client-secret changes require restarting Dashboards. Changes to groups are reflected in newly issued tokens.

Local administrator login remains available for recovery. Its random password is stored root-only at `/var/lib/opensearch-bootstrap/admin-password`; do not put it into shell arguments or logs. Service credentials are generated once and persisted alongside it. The admin TLS certificate is also root-only. Back up these credentials with the backend data.

Vector reads its backend password through its native `file` secret backend from `/var/lib/vector/opensearch-secrets.json`, owned by `vector` with mode `0400`. No environment-variable interpolation is needed. Its required startup healthcheck prevents ingestion from starting when backend authentication fails. The generic role check resolves a fixture secret through the same mechanism.

## Search in Dashboards

Use **OpenSearch Dashboards > Discover** in the **Global** tenant. The initial application setup creates three index patterns: `logs-*` for all logs, `logs-system-*` for system/application logs and `logs-firewall-*` for firewall events. All three use `@timestamp` as their time field. The initial defaults select `logs-*` and the last 24 hours. Reload the page after initialization and check the selected time range when Discover shows no hits.

Index patterns and UI defaults are persistent Dashboards application data stored in OpenSearch, not additional NixOS services. On a fresh empty backend, create them once under **Management > Dashboards Management > Index patterns**, select `@timestamp` and set `logs-*` as the default. Existing saved searches, patterns and user settings remain editable through the UI.

The welcome prompt mentioning `data_source.enabled`, `workspace.enabled` and `explore.enabled` advertises optional features for multiple data sources, workspaces and the newer Explore application. The single-backend setup uses the standard Discover application and keeps those features disabled. In particular, enabling workspaces would require revisiting the existing Security plugin multi-tenancy setup.

## Processing and retention

Normalization preserves the original journal event under `journal` and the original message in `event.original`. Journal fields are retained in `_source` without dynamic indexing. Application JSON lives under `application`, using `flat_object` to prevent arbitrary application fields from creating mappings or overwriting host metadata. Important host, service, event, IP and port fields have explicit mappings. Malformed JSON remains searchable as text with `error.message`.

Firewall properties share the `firewall.*` namespace. Common log metadata uses `@timestamp`, `host.name`, `message`, `event.dataset` and the original journal event.

| Field | Meaning |
| --- | --- |
| `firewall.src`, `firewall.dst` | Source and destination IP addresses |
| `firewall.sport`, `firewall.dport` | Source and destination ports |
| `firewall.in`, `firewall.out` | Incoming and outgoing interfaces from `IN` and `OUT`; empty tokens stay empty, absent tokens omit the field |
| `firewall.proto` | Protocol in lowercase, such as `tcp`, `udp` or `icmp` |
| `firewall.action` | Logged decision or state, such as `allow`, `deny`, `drop` or `established` |
| `firewall.rule` | Named rule from the `RULE` token |
| `firewall.chain` | Chain label from the `CHAIN` token |
| `firewall.error` | Firewall parsing error, when present |

The initial firewall parser recognizes Linux `IN`, `OUT`, `SRC`, `DST`, `PROTO`, `SPT` and `DPT` tokens and common DROP/REJECT/ACCEPT prefixes. It supports IPv4 and IPv6 and leaves invalid IPs out of typed fields. Native NixOS `refused connection:` and `refused packet:` prefixes map to `firewall.action = "deny"`, because the prefix is shared by drop and reject policies. Site firewall policy enables refused TCP connection logging and reverse-path-drop logging. The `rpfilter drop:` prefix maps to `firewall.action = "drop"`. Check `journalctl -k` for source events when `logs-firewall-*` is empty. Real firewall samples should be compared before rollout; arbitrary custom prefixes do not imply an action automatically.

SSH firewall decisions are emitted by the [SSH accept rule](network.md#native-service-integration) with `CHAIN=I ACTION=allow RULE=ssh`. Vector stores the metadata in `firewall.chain`, `firewall.action` and `firewall.rule`. Search `logs-firewall-*` for `firewall.rule: ssh AND firewall.action: allow`. The event describes the firewall's decision on incoming SSH traffic reaching this rule. SSH authentication results are emitted by sshd. The parser also accepts the same `CHAIN`, `ACTION` and `RULE` prefix format from other firewall sources.

Vector writes through the aliases `logs-system` and `logs-firewall`. Each index has one primary shard and no replicas. ISM rolls over at seven days or 5 GB and deletes indices after the configured retention age measured from index creation; retention is therefore index-granular. Empty indices may wait for their first document before rollover. Configuration changes update the policy and templates and add compatible declared fields to existing log-index mappings. Existing field types remain fixed.

The role also sets the cluster's default replica count and ISM history replica count to zero, and reconciles existing index replica counts to zero. This includes hidden ISM indices, which otherwise keep a single-node cluster yellow despite healthy log indices.

Managed security configuration, internal users, roles and role mappings are applied from the role at startup. Changes made to those objects through the Security UI are overwritten; keep them in Nix. Saved searches and dashboards remain normal application data. Bootstrap uses the packaged default built-in roles/action groups but replaces the demo users with generated service and recovery credentials.

Remap failures go to dated JSONL files under `/data/vector/rejected`, retained for 14 days. Invalid JSON/IP input retains the original event. Firewall address errors are recorded under `firewall.error`. Permanent OpenSearch bulk rejections, such as mapping errors, are logged by Vector and are not automatically written to that file output. Watch Vector errors and dropped-event metrics. Persistent buffers and acknowledgements improve delivery but do not provide exactly-once semantics or protect against deleted journals, full disks, UDP loss or permanently rejected events. Replays may create duplicates.

## Validation and operation

```sh
just eval
just diff wy-q1rs
# On a Linux builder, or on Q1RS with this source available:
nix build .#checks.x86_64-linux.logging --no-link --print-build-logs
```

The logging check compiles the actual Vector configuration, exercises JSON/firewall/error cases, runs ShellCheck and verifies that credential generation is idempotent. `just diff` builds without activation. Follow the normal [deployment procedure](deployment.md) for publishing through comin. Enable the client role on one host first and verify a uniquely identifiable test event in Dashboards before a fleet rollout.

On Q1RS, check `/data` before starting services and inspect both the backend and delivery path:

```sh
findmnt /data
sudo systemctl --failed
sudo journalctl -u opensearch -u opensearch-config -u vector -u opensearch-dashboards -n 100 --no-pager
sudo curl --cacert /var/lib/opensearch-pki/ca.pem \
  --cert /var/lib/opensearch-pki/admin.pem --key /var/lib/opensearch-pki/admin-key.pem \
  https://localhost:9200/_cluster/health
```

OpenSearch and Dashboards are pinned to the same version, currently 3.5.0. The existing stable and unstable inputs both ship OpenSearch 3.5.0 with Dashboards 3.9.0, so `modules/roles/opensearch/packages/opensearch-dashboards` temporarily selects the official matching 3.5.0 archive with its published checksum. Upgrade the pair together; the server role asserts version equality.

References: [OpenSearch OIDC](https://docs.opensearch.org/3.5/security/authentication-backends/openid-connect/), [native Dashboards TLS](https://docs.opensearch.org/3.5/install-and-configure/install-dashboards/tls/), [OpenBao OIDC provider](https://openbao.org/docs/secrets/identity/oidc-provider/).
