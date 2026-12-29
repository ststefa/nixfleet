# Incus virtual machine host

The Incus role provides a single-host foundation for virtual machines. Nixfleet owns the daemon, API, storage pool, bridge and default profile; guest instances and future scenario resources can be managed separately. The role is configured but not yet enabled on `wy-lsv6` and uses the native NixOS Incus LTS package and web UI when enabled.

## Storage and networking

The `default` directory pool uses `/data/incus` on the host's data filesystem. Incus waits for the filesystem before creating the directory and starting. The directory backend is simple, but does not offer the fast snapshots or optimized copies of a suitable block-based backend. Do not remove or reformat the pool while it contains instances.

The managed `incusbr0` bridge uses `10.77.42.1/24`, IPv4 NAT, DHCP and DNS; IPv6 is disabled on this bridge. Check that the subnet does not overlap any LAN, VPN or other route before deployment. NAT permits guest-initiated outbound connections but does not make guest addresses directly reachable from the LAN; inbound access needs a separate route or forwarding arrangement.

The role enables IPv4 forwarding on the host. The current host firewall does not filter forwarded traffic, so this bridge is not a security boundary between guests and networks reachable through the host. If forward filtering is enabled, the role allows traffic from `incusbr0` through the configured management interface; inspect the effective rules and return traffic after deployment.

The API and UI are exposed through Caddy at `https://incus.heldenzeit.net`. Caddy requires a client certificate from the configured dedicated CA and accepts requests only from `192.168.11.0/24`. Caddy connects to the local Incus Unix socket as a member of `incus-admin`; every accepted client has full Incus administrative access and shares Caddy's Incus identity. Caddy itself also has that access. Protect the client CA and keys accordingly. The Incus API has no separate network listener in this configuration.

Incus preseed creates and updates its declared entities but does not remove entities removed from the configuration. Do not also manage the pool, bridge or default profile through another controller. Changing a pool driver or other incompatible existing configuration requires a planned migration.

## Verify the host

Evaluation alone does not establish that the bridge, firewall or VM networking works. After a controlled deployment, inspect the service and its actual configuration on `wy-lsv6`:

```sh
systemctl status incus incus-preseed --no-pager
findmnt /data
sudo incus info
sudo incus storage list
sudo incus network list
sudo incus profile show default
sudo nft list ruleset
```

Check the bridge's DHCP and DNS, outbound connectivity and return traffic with a disposable VM. Verify that the API rejects requests without an authorized client certificate and from outside the management network. Check the console and client access before relying on them for recovery. A live VM, routing and UI test is still required after installation.

## Connect a client

Before enabling Caddy, install the server certificate and key at `/var/lib/caddy/tls/incus.heldenzeit.net/fullchain.pem` and `privkey.pem`, following the site's certificate distribution process. Also install the dedicated client CA's public certificate as `/var/lib/caddy/tls/incus.heldenzeit.net/client-ca.pem`. Caddy must be able to read these files. The client CA is distinct from the server certificate; keep its private key off the host and outside Git. Caddy cannot start until the files exist.

Issue a client-authentication certificate from that CA for each administrator and import it into the browser's certificate store. Connect to `https://incus.heldenzeit.net` and verify the server certificate. Removing or replacing trust in the client CA requires a Caddy reload; certificate revocation and individual authorization are not provided by this configuration. Plan certificate rotation accordingly.

For CLI access, configure the Incus client to use a CA-issued client certificate and private key when adding the HTTPS remote. Caddy authenticates the client; an Incus trust token does not authorize a client at Caddy. Confirm the remote connection and console access in a live test before depending on them. See the [Incus remote documentation](https://linuxcontainers.org/incus/docs/main/remotes/).
