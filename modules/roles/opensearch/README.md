# OpenSearch roles

See [OpenSearch as a reference](../../README.md#opensearch-as-a-reference) for how the client and server fit into the module architecture.

Use the client to forward a host's journal. Use the server to collect and search logs, including its own journal. Choose only one role per host.

The [site](../../../site/roles/opensearch.nix) supplies shared settings. Each server declares its own identity and credentials, as in the [wy-q1rs example](../../../hosts/wy-q1rs/logging.nix). See the [operating guide](../../../docs/opensearch.md) for storage, certificates, sign-in and verification.

Run the [role checks](tests/) on an x86_64 Linux builder with `nix build .#checks.x86_64-linux.logging --no-link --print-build-logs`.
