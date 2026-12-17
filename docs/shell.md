# Shell settings

Use [site shell policy](../site/common/shell.nix) for shared aliases and Bash history preferences. Keep service shortcuts with the service that provides them. Put machine-specific changes in the host configuration.

For example, `cost` shows Comin status and `colo` follows its journal. Inspect a host’s merged aliases with `just config <hostname> environment.shellAliases`. Open a new login shell after activation to pick up changes.

See [Atuin](atuin.md) for synchronized history and the [shell module](../modules/common/shell.nix) for native option aliases.
