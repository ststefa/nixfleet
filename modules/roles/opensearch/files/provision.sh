#!/usr/bin/env bash
set -euo pipefail
umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Start from the packaged built-in roles/action groups, with no demo users.
cp "$OPENSEARCH_PACKAGE"/config/opensearch-security/*.yml "$work/"
cp "$BOOTSTRAP_DIR/internal_users.yml" "$work/internal_users.yml"
# The upstream files are YAML; use Python to merge the declarative additions.
python3 - "$work" "$SECURITY_ROLES" "$SECURITY_MAPPINGS" <<'PY'
import json
from pathlib import Path
import sys
import yaml
root = Path(sys.argv[1])
for filename, additions in [("roles.yml", sys.argv[2]), ("roles_mapping.yml", sys.argv[3])]:
    path = root / filename
    value = yaml.safe_load(path.read_text())
    value.update(json.loads(Path(additions).read_text()))
    path.write_text(json.dumps(value))
PY
if [ -n "$OIDC_CLIENT_ID_FILE" ]; then
    test -s "$OIDC_CLIENT_ID_FILE"
    jq --rawfile id "$OIDC_CLIENT_ID_FILE" \
        '.config.dynamic.authc.openid.http_authenticator.config.required_audience = ($id | rtrimstr("\n"))' \
        "$SECURITY_CONFIG" > "$work/config.yml"
else
    cp "$SECURITY_CONFIG" "$work/config.yml"
fi

export OPENSEARCH_JAVA_HOME="$JAVA_HOME"
bash "$OPENSEARCH_PACKAGE/plugins/opensearch-security/tools/securityadmin.sh" \
    -h localhost -p 9200 -icl \
    -cacert "$PKI_DIR/ca.pem" -cert "$PKI_DIR/admin.pem" -key "$PKI_DIR/admin-key.pem" \
    -cd "$work"

request() {
    curl --silent --show-error --fail-with-body --connect-timeout 5 --max-time 60 \
        --cacert "$PKI_DIR/ca.pem" --cert "$PKI_DIR/admin.pem" --key "$PKI_DIR/admin-key.pem" \
        -H 'Content-Type: application/json' "$@"
}
base=https://localhost:9200
# This role owns a single-node cluster, including the ISM system indices.
request -X PUT "$base/_cluster/settings" --data-binary \
    '{"persistent":{"cluster.default_number_of_replicas":0,"plugins.index_state_management.history.number_of_replicas":0}}'
policy_url="$base/_plugins/_ism/policies/nixfleet-logs"
status=$(curl --silent --show-error --output "$work/policy.json" --write-out '%{http_code}' \
    --cacert "$PKI_DIR/ca.pem" --cert "$PKI_DIR/admin.pem" --key "$PKI_DIR/admin-key.pem" "$policy_url")
case "$status" in
    200)
        sequence=$(jq -r '._seq_no' "$work/policy.json")
        term=$(jq -r '._primary_term' "$work/policy.json")
        policy_url="$policy_url?if_seq_no=$sequence&if_primary_term=$term"
        ;;
    404) ;;
    *) cat "$work/policy.json" >&2; exit 1 ;;
esac
request -X PUT "$policy_url" --data-binary "@$INDEX_POLICY"
for category in system firewall; do
    request -X PUT "$base/_index_template/logs-$category" --data-binary "@$INDEX_TEMPLATES/$category.json"
    status=$(curl --silent --show-error --output /dev/null --write-out '%{http_code}' \
        --cacert "$PKI_DIR/ca.pem" --cert "$PKI_DIR/admin.pem" --key "$PKI_DIR/admin-key.pem" \
        "$base/_alias/logs-$category")
    case "$status" in
        200) ;;
        404)
            jq -n --arg alias "logs-$category" '{aliases: {($alias): {is_write_index: true}}}' > "$work/index.json"
            request -X PUT "$base/logs-$category-000001" --data-binary "@$work/index.json"
            ;;
        *) echo "Unexpected alias lookup status: $status" >&2; exit 1 ;;
    esac
    # Add declared fields to existing log indices as well as future rollovers.
    jq '.template.mappings' "$INDEX_TEMPLATES/$category.json" > "$work/mappings.json"
    request -X PUT "$base/logs-$category-*/_mapping" --data-binary "@$work/mappings.json"
done
request -X PUT "$base/_all/_settings?expand_wildcards=all" --data-binary '{"index":{"number_of_replicas":0}}'
