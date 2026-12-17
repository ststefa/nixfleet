# Automatic reboots

After a successful `switch`, the fleet checks whether the deployed kernel differs from the booted kernel. The default is to reboot immediately when required. An unchanged kernel can still require a manual reboot for changes such as kernel command-line arguments.

A `boot` deployment can require a restart to activate its prepared generation. A temporary `test` activation never triggers one. The check skips paused or unsuccessful deployments and protects a different manually activated system.

## Choose a maintenance time

Set a host's local check time in its configuration. Stagger machines that provide the same service.

```nix
nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
```

A missed check waits for the next scheduled time. Set `at = null;` for immediate checks or `nixfleet.services.comin.reboot.enable = false;` to manage reboots manually.

## Verify a reboot

Check `just status` and confirm the running kernel with `uname -r`. On the host, inspect `sudo journalctl -u comin-reboot.service` for the decision. The service runs once per check and normally appears inactive afterwards. Only scheduled checks have a timer.

See [deployment](deployment.md) and the [reboot policy](../modules/services/comin-reboot.nix).
