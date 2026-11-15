# Shared shell configuration

`mkHost` imports `modules/common/shell.nix` for every host. The module exposes native NixOS shell settings under `nixfleet.common.shell`, so hosts and service modules can contribute aliases and initialization code through one interface. The settings apply system-wide through NixOS's shell integration, including the shared primary user and root; they are not written to individual home directories.

## Options and defaults

- `shellAliases` aliases `environment.shellAliases`. Values are command strings, paths or `null`. Different alias names merge; individual values can be overridden. Null disables an alias in the generated shell configuration.
- `shellInit` aliases `environment.shellInit`: initialization code for shells that consume the common NixOS hook.
- `interactiveShellInit` aliases `environment.interactiveShellInit`: initialization code for interactive shells, including functions.
- `loginShellInit` aliases `environment.loginShellInit`: initialization code for login shells.

`site/common/shell.nix` supplies overridable defaults for `la = "ll -A"`, `syc = "systemctl"`, `joc = "journalctl"`, `nec = "networkctl"` and `rec = "resolvectl"`. Native NixOS aliases such as `ls`, `ll` and `l` retain their upstream values. Initialization hooks have no additional fleet defaults; native modules and hosts can contribute text normally.

Use portable sh syntax in the common initialization hooks. Shell-specific code belongs in native options such as `programs.bash.interactiveShellInit`; the Atuin module keeps its own shell integration there or in the native Atuin module. The new interface does not change a user's default shell or replace existing shell initialization.

`site/common/shell.nix` configures interactive Bash history through `programs.bash.interactiveShellInit`. These settings apply to all users, including root, when they start a new interactive Bash session. Users can override them later in their own `.bashrc`; hosts can append overrides through `programs.bash.interactiveShellInit = lib.mkAfter ...`. These Bash settings do not configure Atuin's separate history database or filters; those belong under `nixfleet.services.atuin.settings`.

## Host contributions

```nix
nixfleet.common.shell.shellAliases = {
  host-status = "systemctl --failed";
  la = "ls -lah";
  "..." = null;
};

nixfleet.common.shell.interactiveShellInit = ''
  mkcd() {
    mkdir -p -- "$1" && cd -- "$1"
  }
'';
```

Different modules can add different alias keys without coordinating a shared list. Fleet and service aliases use `lib.mkDefault` for each value, so an ordinary host assignment overrides them. Conflicting non-default definitions for the same alias use normal NixOS merge rules and require an explicit resolution. Prefer per-key overrides over replacing the entire alias set, which would also discard contributions from other modules.

Initialization text merges as lines. For ordering relative to native fragments, apply `lib.mkBefore`, `lib.mkAfter` or `lib.mkOrder` at the native option path; alias forwarding consumes line-order annotations before forwarding. See [option aliases and ordering](module-options.md#native-options-and-aliases).

The [Example Host configuration](../hosts/example/configuration.nix) includes host aliases, a service-alias override, a disabled alias, a shell function and a login hook.

## Service contributions

The collectd module contributes its own aliases only while the service is enabled:

```nix
nixfleet.common.shell.shellAliases = lib.mkIf config.services.collectd.enable {
  collectd-status = lib.mkDefault "systemctl status collectd.service";
  collectd-logs = lib.mkDefault "sudo journalctl -u collectd.service -f";
};
```

The service owns these defaults rather than putting service knowledge in the common shell module. A host can override or disable either alias through the same `nixfleet.common.shell.shellAliases` option. Disabling collectd removes its aliases unless another module explicitly contributes them. The shell module only supplies command shortcuts; it does not grant permissions to execute them.

`site/services/comin.nix` contributes `cost = "sudo comin status"` and `colo = "sudo journalctl -fu comin"` through the same interface. Both are per-key defaults and can be overridden or disabled with null by a host.

## Inspect and activate

```sh
just config '<hostname>' nixfleet.common.shell
```

After deployment, start a new shell session so it reads the generated configuration. In Bash, inspect an alias with `alias collectd-status` or a function with `type mkcd` after enabling that example. Existing sessions retain their current definitions until reinitialized; a reboot is not required for aliases alone.
