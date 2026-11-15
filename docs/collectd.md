# Shared collectd configuration

<!-- TOC -->

- [Fleet options](#fleet-options)
- [Shell aliases](#shell-aliases)
- [Systemd startup ordering](#systemd-startup-ordering)

<!-- /TOC -->

`mkHost` imports `modules/services/collectd.nix` for every host. `site/services/collectd.nix` enables monitoring and selects the plugin set, minimal package build and Prometheus endpoint on TCP 9103. The implementation supplies the 30-second collection interval, FQDN hostname and service dependencies. Host configurations no longer duplicate the collectd block or its systemd dependencies. The firewall opening for TCP 9103 is owned by this module and is present only while collectd is enabled.

## Fleet options

The module aliases the native options `enable`, `buildMinimalPackage`, `extraConfig` and `plugins` under `nixfleet.services.collectd`. The names, types and merge rules remain those of `services.collectd`. Enabling the service and building the minimal package are overridable defaults. Individual plugin configuration strings are also defaults, so hosts can add or override plugins normally.

The default plugins are `cpu`, `cpufreq`, `df`, `disk`, `interface`, `irq`, `load`, `memory`, `sensors` and `write_prometheus`. The minimal build compiles only the configured plugins plus the native module's syslog plugin, preserving the existing avoidance of unnecessary optional dependencies. The interval and FQDN fragment is assigned directly to `services.collectd.extraConfig` with `lib.mkAfter`. A lines alias processes ordering before forwarding its merged text, so placing `mkAfter` at the alias would lose its ordering relative to native fragments. The native assignment preserves the FQDN override after the native short hostname. Host additions remain additive; use the native option when their position relative to native fragments matters.

To disable collectd on a host:

```nix
nixfleet.services.collectd.enable = false;
```

The collectd-specific network dependencies and TCP 9103 opening are then omitted as well. Another module can still explicitly open that port. Other native collectd options remain available through `services.collectd`; this is not an alias of the entire upstream namespace.

## Shell aliases

While enabled, collectd also contributes `collectd-status` (`systemctl status collectd.service`) and `collectd-logs` (`sudo journalctl -u collectd.service -f`) through `nixfleet.common.shell.shellAliases`. Each is an overridable default and can be disabled with null. The aliases disappear when collectd is disabled unless another module defines them. See [shared shell configuration](shell.md).

## Systemd startup ordering

The shared module preserves both existing dependencies:

```nix
systemd.services.collectd = {
  requires = [ "network-online.target" ];
  after = [ "network-online.target" ];
};
```

`Requires` pulls `network-online.target` into the activation transaction. `After` orders collectd behind that target; an ordering dependency alone does not pull a target in. The native collectd module's existing `After=network.target` is retained too. These definitions are conditional on collectd being enabled and do not create a separate collectd unit when it is disabled.

What counts as online is determined by the host's existing network manager and wait-online service. The target synchronizes startup; it does not continuously monitor connectivity or guarantee that DNS or a remote monitoring server is reachable. The extraction does not change wait-online settings or weaken the previous `Requires` dependency. See [systemd's network-online.target documentation](https://www.freedesktop.org/software/systemd/man/latest/systemd.special.html#network-online.target).

Inspect the evaluated dependencies from the checkout:

```sh
just config wy-q1rs systemd.services.collectd.requires
just config wy-q1rs systemd.services.collectd.after
just config wy-q1rs nixfleet.services.collectd
```

After deployment, inspect the actual unit on a host:

```sh
systemctl show collectd.service -p Requires -p After
systemctl cat collectd.service
```

Evaluation verifies the configured unit and dependencies. It does not by itself prove a successful Linux build, collectd runtime startup or an actual boot sequence.
