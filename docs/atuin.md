# Atuin shell history

Hosts on different NixOS releases can share [Atuin preferences](../site/services/atuin.nix). The [module](../modules/services/atuin.nix) chooses the shell integration for each release. A host can also use the CLI from unstable while keeping its base system pinned.

The shell selects the shared configuration through `ATUIN_CONFIG_DIR`. If a preference seems ineffective, start a new login shell and check that variable before editing a personal configuration file.

To opt out on one machine, set `nixfleet.services.atuin.enable = false;` in its host configuration.
