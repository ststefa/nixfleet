# Incus virtual machine host

The Incus role provides a single-host foundation for virtual machines. Nixfleet owns the daemon, API, storage pool, bridge and default profile; guest instances and future scenario resources can be managed separately. The role is enabled in the configuration for `wy-lsv6` and uses the native NixOS Incus LTS package and web UI.

## Storage and networking

The `default` directory pool uses `/data/incus` on the host's data filesystem. Incus waits for the filesystem before creating the directory and starting. The directory backend is simple, but does not offer the fast snapshots or optimized copies of a suitable block-based backend. Do not remove or reformat the pool while it contains instances.

The managed `incusbr0` bridge uses `10.77.42.1/24`, IPv4 NAT, DHCP and DNS; IPv6 is disabled on this bridge. Check that the subnet does not overlap any LAN, VPN or other route before deployment. NAT permits guest-initiated outbound connections but does not make guest addresses directly reachable from the LAN; inbound access needs a separate route or forwarding arrangement.

The role enables IPv4 forwarding on the host. The current host firewall does not filter forwarded traffic, so this bridge is not a security boundary between guests and networks reachable through the host. If forward filtering is enabled, the role allows traffic from `incusbr0` through the configured management interface; inspect the effective rules and return traffic after deployment.

The API and UI are exposed through Caddy at `https://incus.heldenzeit.net`, accepting requests from `192.168.11.0/24`. Incus listens on `127.0.0.1:8443` and authenticates users through OpenBao OIDC. Caddy verifies Incus's generated server certificate and does not use the administrative Unix socket. The public server certificate and the certificate on the local Incus listener are separate.

Caddy sends the client address to Incus using PROXY protocol v1, and Incus trusts PROXY headers from `127.0.0.1`. Caddy uses separate HTTP/1.1 upstream connections without keep-alive so that a connection's client address is not reused for another client. Local processes able to reach the listener can also present a PROXY header; the address therefore depends on trust in local processes. Verify actual client addresses after deployment.

## Access and projects

OpenBao supplies the user's group names in the `groups` claim. Other applications' groups can be present in the same claim; Incus checks only the three configured names. Authentication and authorization are separate, so a successful login alone does not grant access.

The shared OpenBao issuer, client ID, scopes, username claim and group names are site defaults in `site/roles/incus.nix`. A host can override these settings when it needs a different identity provider or group mapping; storage, networking and the public hostname are selected by each host.

- `ics_admin` has full Incus administration rights, including powerful access to the host.
- `ics_user` can view infrastructure and manage instances, images, profiles and storage volumes in the shared restricted `lab` project. Users can access each other's lab instances, including their console and files. The project has no CPU, memory or storage quota configured.
- `ics_guest` can view ordinary resource information and host resource totals, but cannot change resources or access instance consoles and files. Names, topology, addresses and other resource metadata may still be visible.

The restricted `lab` project limits host-sensitive instance settings; it does not isolate guest networking from the LAN. Group membership controls the grants, while OpenBao's application assignment must also allow the intended users to log in. Before activation, make sure at least one intended administrator actually receives `ics_admin` in the claim; local administrators can recover access through the Incus Unix socket. Verify each role with separate accounts after deployment.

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

Check the bridge's DHCP and DNS, outbound connectivity and return traffic with a disposable VM. Verify that the API rejects unauthenticated requests and that Caddy rejects requests from outside the management network. Check OIDC login, a non-authorized user and the VM console before relying on them. A live VM, routing and UI test is still required after installation.

## Connect a client

Before enabling the role, install the server certificate and key at `/var/lib/caddy/tls/incus.heldenzeit.net/fullchain.pem` and `privkey.pem`, following the site's certificate distribution process. Caddy must be able to read both files. Incus generates its own server certificate for the local HTTPS listener; Caddy waits for Incus and uses that certificate as its upstream trust anchor. Verify this startup sequence and certificate access on the host.

The host selects the OpenBao `incus` provider and requests the `openid`, `incus` and `groups` scopes, using `preferred_username` as the Incus username. The `incus` scope must supply a non-empty `preferred_username`; the `groups` scope supplies the `groups` array, for example through `{{identity.entity.groups.names}}`. Define each claim in only one requested scope. The public OpenBao OIDC client must use PKCE, have the redirect URI `https://incus.heldenzeit.net/oidc/callback` and be allowed by the provider. The client ID is not a secret, but credentials must not be put in the Nix store. Test the login in the browser and verify the effective claims and permissions for each group and for a user without an Incus group.

The Incus browser login uses the authorization-code flow with PKCE. Its interactive CLI uses the device authorization flow, which the currently inspected OpenBao provider does not advertise. Browser login compatibility has not yet been tested, and non-interactive CLI or Terraform authentication remains to be designed separately. See the [Incus authentication documentation](https://linuxcontainers.org/incus/docs/main/authentication/).
