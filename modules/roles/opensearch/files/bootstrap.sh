#!/usr/bin/env bash
set -euo pipefail
umask 077
install -d -m 0700 "$BOOTSTRAP_DIR"
install -d -m 0755 "$PKI_DIR"

# Internal TLS is required by the Security plugin. These certificates never
# leave this single-node backend; the browser uses the Certbot certificate.
if [ ! -s "$PKI_DIR/ca-key.pem" ]; then
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$PKI_DIR/ca-key.pem"
fi
if [ ! -s "$PKI_DIR/ca.pem" ] || \
   ! openssl x509 -noout -text -in "$PKI_DIR/ca.pem" | grep -F 'Certificate Sign' > /dev/null; then
    openssl req -x509 -key "$PKI_DIR/ca-key.pem" -days 3650 \
        -subj /CN=nixfleet-opensearch-ca -out "$PKI_DIR/ca.pem" \
        -addext 'basicConstraints=critical,CA:TRUE' \
        -addext 'keyUsage=critical,keyCertSign,cRLSign'
fi
for identity in node admin; do
    if [ ! -s "$PKI_DIR/$identity.pem" ] || \
       ! openssl x509 -checkend 2592000 -noout -in "$PKI_DIR/$identity.pem"; then
        openssl req -new -newkey rsa:3072 -nodes \
            -subj "/CN=opensearch-$identity" \
            -keyout "$PKI_DIR/$identity-key.pem" -out "$PKI_DIR/$identity.csr"
        if [ "$identity" = node ]; then
            printf '%s\n' 'subjectAltName=DNS:localhost,IP:127.0.0.1' \
                'extendedKeyUsage=serverAuth,clientAuth' > "$PKI_DIR/extensions"
        else
            printf '%s\n' 'extendedKeyUsage=clientAuth' > "$PKI_DIR/extensions"
        fi
        openssl x509 -req -days 365 -in "$PKI_DIR/$identity.csr" \
            -CA "$PKI_DIR/ca.pem" -CAkey "$PKI_DIR/ca-key.pem" -CAcreateserial \
            -extfile "$PKI_DIR/extensions" -out "$PKI_DIR/$identity.pem"
    fi
done
chmod 0644 "$PKI_DIR/ca.pem" "$PKI_DIR/node.pem" "$PKI_DIR/admin.pem"

install -d -m 0700 -o opensearch -g opensearch "$OPENSEARCH_DATA" "$OPENSEARCH_DATA/config" "$OPENSEARCH_DATA/config/tls"
install -d -m 0700 -o vector -g vector "$VECTOR_DATA"
install -d -m 0700 -o vector -g vector "$VECTOR_DATA/rejected"
for file in ca.pem node.pem node-key.pem; do
    install -m 0600 -o opensearch -g opensearch "$PKI_DIR/$file" "$OPENSEARCH_DATA/config/tls/$file"
done

python3 "$CREDENTIAL_SCRIPT"
install -d -m 0711 -o opensearch-dashboards -g opensearch-dashboards "$DASHBOARDS_DIR"
if [ -f "$DASHBOARDS_DIR/opensearch_dashboards.yml" ]; then
    chmod 0600 "$DASHBOARDS_DIR/opensearch_dashboards.yml"
fi
install -m 0400 -o opensearch-dashboards -g opensearch-dashboards \
    "$BOOTSTRAP_DIR/kibanaserver-password" "$DASHBOARDS_DIR/backend-password"
install -m 0400 -o opensearch-dashboards -g opensearch-dashboards \
    "$BOOTSTRAP_DIR/cookie-password" "$DASHBOARDS_DIR/cookie-password"
chmod 0755 "$DASHBOARDS_DIR"
install -d -m 0700 -o vector -g vector /var/lib/vector
install -m 0400 -o vector -g vector "$BOOTSTRAP_DIR/vector-secrets.json" /var/lib/vector/opensearch-secrets.json

# Existing bootstrap files may predate the current file permission policy.
find "$BOOTSTRAP_DIR" -maxdepth 1 -type f -exec chmod go-rwx -- {} +
chmod 0755 "$BOOTSTRAP_DIR"
