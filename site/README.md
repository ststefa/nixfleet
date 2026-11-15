# Site configuration

One nixfleet checkout manages exactly one site. The flake imports `site-defaults.nix` for every registered host. This entry point explicitly imports the shared policy files under `common/`, `services/` and `roles/`.

| File | Site policy |
| --- | --- |
| `common/network.nix` | Host DNS domain and per-network DNSSEC exceptions |
| `common/wireless.nix` | WLAN SSID and its OpenBao secret declaration, applied when wireless is enabled |
| `common/users.nix` | Administrator public SSH keys for the host's `mainUser` |
| `common/sudo.nix` | Sudo access and authentication timeout |
| `common/regional.nix` | Timezone, locale, console font and keyboard layout through `modules/common/regional.nix` |
| `common/nix.nix` | Garbage-collection schedule and retention |
| `common/packages.nix` | Shared system package selection |
| `common/shell.nix` | Shell aliases and Bash history preferences |
| `common/firewall.nix` | Named `http` allowance for TCP 80/443 and native refused/reverse-path logging policy |
| `services/atuin.nix` | Atuin activation, sync endpoint and user preferences |
| `services/collectd.nix` | Monitoring activation and plugin selection |
| `services/comin.nix` | Deployment activation, Git remote, SSH server trust, confirmation, reboot and retention policy |
| `services/openssh.nix` | SSH service activation, access policy and contribution to `rules.ssh` |
| `services/resolved.nix` | Resolver activation and DNSSEC policy for the supported NixOS releases |
| `services/locate.nix` | Locate service activation |
| `services/logind.nix` | Keep user managers for 60 seconds after the last logout to reduce deployment activation races |
| `services/secrets.nix` | Secret updater activation and OpenBao address |
| `roles/opensearch.nix` | Logging endpoint, cluster name, Dashboards session TTL, OIDC provider, scopes and group mappings |

The reusable modules under `../modules/` declare options, implement services and supply technical defaults. Site files assign the declared `nixfleet.*` options or native NixOS options through normal module configuration. Use `lib.mkDefault` for overridable policy. Native declarations such as the DNSSEC per-network submodule can express policy directly when the upstream API needs them.

Site policy enables the shared baseline services. Hosts select hardware profiles, enable optional roles and supply machine-specific overrides. Site files can condition policy on an enabled feature, as the WLAN file does. Keep host selection and hostname-specific exceptions in `hosts/`.

Administrator keys are additive so host-specific keys, including the certificate distributor's key, merge with them. The sudo timeout uses `lib.mkBefore` to merge with native sudoers fragments. Other lists follow normal NixOS merging and override priorities.

Set `nixfleet.common.packages.include` to replace the shared package selection or use `.exclude` to remove selected packages from that contribution. Additional `environment.systemPackages` entries merge normally. Required site addresses such as `nixfleet.services.secrets.address` must be supplied when the corresponding service is enabled. Keep private keys, tokens, passwords and secret contents in runtime files outside Git and the Nix store.

See the [module and site convention](../docs/module-options.md#roles-and-site-defaults) and the [option reference](../docs/options.md).
