# Central logging

Clients use Vector to forward their journals to a central server. OpenSearch stores the events and Dashboards provides search. The server reads its own journal directly, so enable only one role per host.

For example, [wy-elo2](../hosts/wy-elo2/configuration.nix) forwards its journal to [wy-q1rs](../hosts/wy-q1rs/logging.nix), which serves [Dashboards](https://osd.heldenzeit.net).

## Search in Dashboards

Open Dashboards, choose the **Global** tenant and open **Discover**. Start with `logs-*` and check the time range. Use `logs-system-*` for application and system events or `logs-firewall-*` for firewall decisions. Narrow results by `host.name`.

On a fresh backend, create these index patterns with `@timestamp` as the time field. Patterns and saved searches are application data. Manage security roles and mappings in Git because deployment reapplies them.

## Add searchable fields

Use this procedure when a new log value should be available as a field for searching or filtering in Dashboards, for example a virtual host from a Caddy access log.

Define the field and its type in the [index mappings](../modules/roles/opensearch/files/index-definitions.nix). The mappings disable dynamic field creation, and application JSON is stored as a `flat_object`; expose fields that need their own Dashboards filter explicitly. Add extraction to the [Vector normalization](../modules/roles/opensearch/files/normalize.vrl) when the event does not already contain the field, and cover the change in the [Vector tests](../modules/roles/opensearch/tests/vector.nix). Use a `keyword` field for exact-match filters, as with `firewall.action` and `caddy.vhost`.

Deploy the server configuration and check that `opensearch-config` and Vector start successfully. The provisioning service updates the index templates for future indices and applies the mapping to existing `logs-system-*` and `logs-firewall-*` indices. Existing documents do not automatically gain values produced by a new normalization rule; those values appear in newly processed events. Changing the type of an existing field requires a migration rather than simply applying a new mapping.

In Dashboards, select the appropriate tenant and open **Management → Dashboards Management → Index Patterns**. For each affected pattern, such as `logs-*` or `logs-system-*`, open it and use **Refresh field list** (the round arrow in the upper right). Then return to Discover and search for a recent event. If a field is reported as unknown, check the deployed mapping and refresh the field list for the pattern currently selected in Discover; the backend mapping and the saved Dashboards field list are separate.

## Connect a host

The [site policy](../site/roles/opensearch.nix) enables the client by default on hosts without the server role and supplies the endpoint. To opt out on a host, set `nixfleet.roles.opensearch.client.enable = false;`. The server also accepts Syslog. Keep ingestion on a trusted network because these inputs use plaintext without client authentication.

Journal retention and local buffering help bridge outages. Full disks, expired journals and rejected events can still cause loss. Replays can create duplicates.

## Bring up the server

Starting the logging server requires its data volume, credentials and dependent services to be ready. Check these in order before testing access through Dashboards.

1. Verify the data volume is mounted before starting the backend or Vector. For example, run `findmnt /data` on [wy-q1rs](storage.md#optional-storage-on-wy-q1rs).
2. Point the Dashboards DNS name at the server. Configure Caddy with a matching certificate chain and private key and proxy to `127.0.0.1:5601`. On wy-q1rs, Certbot on apume distributes these files and reloads Caddy after renewal. The backend uses a separate internal CA.
3. Configure OpenBao sign-in and provision the [host identity](secrets.md). Declare the required secret files in the server configuration.
4. Once credentials and certificates are available, start Caddy and `opensearch-config`, then Vector and Dashboards. Verify sign-in and search for a recent event from a client.

Back up the backend data, internal PKI and bootstrap credentials together. Local administrator access remains available for recovery. Keep the password in `/var/lib/opensearch-bootstrap/admin-password` out of command arguments and logs.

## OpenBao sign-in

OpenBao owns the OIDC client, provider and group assignments. Append `/auth/openid/login` to the public Dashboards URL to obtain the callback URL. Both the server and browsers must reach the HTTPS issuer.

Match the scopes and group assignments to the [site policy](../site/roles/opensearch.nix). Choose a unique, stable identity claim for each user. Changing it also changes the user’s private tenant.

Store the generated `client_id` and `client_secret` at the OpenBao path declared by the server host. A client ID change requires rerunning `opensearch-config`. A secret change requires restarting Dashboards. Sign in again to pick up changed group membership.

## Diagnose missing events

Check the source journal, then Vector on the client and server, followed by the OpenSearch backend. Inspect `journalctl -u vector` for delivery failures. Transformation failures can also appear under `/data/vector/rejected`. Backend rejections may appear only in the journal.

See the [role and its checks](../modules/roles/opensearch/README.md) for implementation and validation.
