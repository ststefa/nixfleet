# Extending Nixfleet with modules and roles

A role packages the decisions needed to run a software component. A host selects the responsibility it takes on, such as collecting logs. The role translates that choice into NixOS services, accounts, storage requirements and network access. Other hosts can make the same choice without copying the implementation.

## Module architecture

The [flake](../flake.nix) assembles a NixOS configuration for each host. It explicitly imports shared modules, the site entry point and the host entry point. Those modules can import other modules in turn. Adding a file to a directory alone has no effect.

| Directory | What belongs here |
| --- | --- |
| [common/](common/) | Shared operating system capabilities such as users, packages and firewall rules |
| [boot/](boot/) | Profiles for firmware, bootloader and kernel requirements |
| [network/](network/) | Profiles for interfaces and connectivity |
| [services/](services/) | Integration of individual services such as OpenSSH or collectd |
| [roles/](roles/) | Software components that hosts can opt into and operate as a unit |

Boot and network profiles are independent choices. A host can also enable several roles together when their requirements are compatible.

## Services and roles

Start with a native NixOS option when it covers the whole change. A service module makes sense when several hosts share an integration. For example, the [OpenSSH module](services/openssh.nix) keeps the firewall allowance aligned with the SSH listener.

The [Caddy integration](../docs/services.md#https-reverse-proxy) provides a shared HTTPS reverse proxy for services on a host while retaining the native NixOS virtual host options.

Use a role when one operational decision should coordinate several settings or services. A backup server might need a storage directory, a service account, a listener and a retention policy. The host can select the server role and its storage location while the role keeps those requirements consistent.

## Configuration layers

A role separates reusable component behavior from site policy and the choice made by an individual host. The following layers show where each decision belongs.

| Decision | Owner | Example |
| --- | --- | --- |
| What does the software require? | Role under `modules/roles/` | A forwarding client needs a destination. |
| What do hosts at this site share? | [Site policy](../site/README.md) | The site supplies a default collector address. |
| Which machine does the work? | [Host configuration](../hosts/) | A host enables forwarding and may choose another destination. |

NixOS merges these definitions into one configuration. The role reads the resulting options through `config`. Keeping host names and site addresses outside the implementation lets another site reuse it with different defaults. See [how priorities and lists combine](../docs/module-options.md#how-settings-combine).

## Develop a new role

A new role begins with an explicit host choice and brings together the configuration needed to support it. The steps below follow the existing module structure.

1. **Define the host's choice.** Start with a disabled-by-default option under `nixfleet.roles.<component>`. Split server and client settings only when hosts can take on distinct responsibilities.
2. **Implement the behavior.** Use `modules/roles/<component>/default.nix` as the entry point. A small role can fit in that file. Split out submodules, scripts or package overrides as the component grows.
3. **Register it explicitly.** Add the role directory to the module list in `mkHost`. Import its submodules unconditionally and use `lib.mkIf` to apply settings when enabled. This makes the options available without starting the software on every host.
4. **Supply shared preferences.** If the role needs site values, add `site/roles/<component>.nix` to [site-defaults.nix](../site/site-defaults.nix). Use `lib.mkDefault` for values a host may override.
5. **Enable it on one host.** Provide the host's identity, storage and secret declarations. Check the effective configuration before expanding the rollout.

[`just roles`](../docs/inventory.md) discovers the first `enable` option along each branch of `nixfleet.roles`. Put distinct role switches at the same level. Nested switches such as `server.oidc.enable` configure a feature of their parent role.

## Integrate with shared infrastructure

Keep each requirement close to the feature that introduces it.

- **Access.** Reuse the service's own account where possible. Give it access to the files it needs. Keep administrator access in [site policy](../site/README.md#administrator-access).
- **Storage.** The host supplies the filesystem. The role declares which services must wait for it. This keeps a missing data disk from silently redirecting writes to the root filesystem.
- **Networking.** Derive [firewall allowances](../docs/network.md#firewall-ownership) from enabled listeners. Avoid opening the same port twice.
- **Secrets.** Let services read [persistent local files](../docs/secrets.md). The host maps those files to its secret source. Account for the first delivery and any reload needed after rotation.

## Test and validate

Evaluate a host with the role enabled and one with it disabled. Check for unintended services, accounts and open ports. Use assertions to explain unsupported platforms or conflicting roles. A disabled role should remain safe to import on every supported host.

For independent checks, create small NixOS configurations with example site values and register the checks in the flake. Run `just eval` across the fleet and `just check` on a platform that includes the new checks. Verify the service and its dependencies on the first deployed host before wider use. See [what each validation step establishes](../docs/lifecycle.md#decide-what-to-verify).

## OpenSearch as a reference

To follow one setting through the system, start with the site default for client hosts:

```nix
nixfleet.roles.opensearch.client.enable = lib.mkDefault (!config.nixfleet.roles.opensearch.server.enable);
```

The [site](../site/roles/opensearch.nix) supplies this default and the collector endpoint; hosts can override it. The [client module](roles/opensearch/client.nix) configures Vector to forward the local journal there. The [server module](roles/opensearch/server.nix) composes storage, search, ingestion and Dashboards. It already collects its own journal, so the role rejects enabling the client on the same host.

The [role tests](roles/opensearch/tests/default.nix) exercise both configurations using example endpoints and credentials. This keeps the tests independent of the deployed machines. See the [operating guide](../docs/opensearch.md) for running the service.
