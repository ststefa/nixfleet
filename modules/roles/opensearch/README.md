# OpenSearch roles

This directory owns the logging feature: its module interfaces, service integration, scripts, package override and tests. Import the directory once; hosts select `nixfleet.roles.opensearch.server.enable` or `nixfleet.roles.opensearch.client.enable`. Both roles default to disabled. Host assignments, OpenBao secret declarations and the Certbot SSH key remain in the host configuration.

| File | Responsibility |
| --- | --- |
| `default.nix` | Register the neutral server and client implementation modules. |
| `server.nix` | Server options, supported-host assertions, shared accounts, directory permissions and firewall policy. |
| `client.nix` | Journal forwarding, the pinned Vector/journalctl selection and the local disk buffer. |
| `backend.nix` | Native OpenSearch service, heap, storage, startup dependencies and HTTPS readiness. |
| `dashboards.nix` | Native Dashboards service, browser TLS, OIDC settings and runtime secret references. |
| `security.nix` | Backend TLS, authentication, permissions, generated credentials and the initialization units. |
| `indices.nix` | Index-policy/template generation and its contribution to the initialization unit. |
| `vector.nix` | Aggregator inputs, normalization, OpenSearch output and rejected-event handling. |
| `paths.nix` | Shared persistent runtime paths. |
| `files/` | Bootstrap/provisioning scripts, journal-source definition, VRL and index definitions. |
| `packages/` | Matching Dashboards package override. |
| `tests/` | Generic role fixtures, Vector tests and the Linux check derivation. |

The implementation uses native NixOS service options. The server module composes its internal modules through normal `imports`; there is no host-name dispatch or additional module loader. `security.nix` owns `opensearch-config.service`; `indices.nix` supplies its index-related environment variables and appends the index artifacts to its restart triggers. This keeps security and index initialization ordered in the existing single service.

The [role and site-defaults convention](../../../docs/module-options.md#roles-and-site-defaults) is implemented through [`site/roles/opensearch.nix`](../../../site/roles/opensearch.nix), a separate NixOS module assigning declared role options with `lib.mkDefault`. Endpoint, cluster name, OIDC discovery URL, scopes and group names are supplied there. Service modules read only `config.nixfleet.roles.opensearch`; they do not import site constants. Hosts can override the defaults through ordinary option assignments.

This directory's entry point imports only the implementation. The fleet composes it with `site/site-defaults.nix`; another checkout can supply its own site parameters without changing this directory. The generic test fixtures use those implementation modules directly and supply example endpoints and group names explicitly. Technical defaults remain in the option declarations. Host-specific activation, secret declarations and certificate deployment identity remain in host files.

From the repository root, `just eval` evaluates all hosts and `just check` runs the checks available on the local platform. On Linux, run `nix build .#checks.x86_64-linux.logging --no-link --print-build-logs` for the logging check. Its test hosts are created independently of the fleet host registry and import the implementation independently of the Home-RZ defaults. The check exercises Java CA parsing, Vector secret resolution, normalization/error cases, ShellCheck and credential idempotence.

See the [operating guide](../../../docs/opensearch.md) for the OpenBao commands, certificate distribution, initial Dashboards setup and deployment procedure.
