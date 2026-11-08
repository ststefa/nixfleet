# Example host

Domain names in examples use `example.org` and its subdomains; replace them with your deployment's values. Actual defaults are defined in the linked Nix modules.

This directory is a template and an override reference. It is absent from `nixosConfigurations`; comin cannot select it as a fleet host. Its hardware file is a placeholder without root or EFI filesystems. No configuration on an existing host changes when these examples are edited.

The defaults come from the modules assembled by `mkHost`. Commented assignments show optional overrides, not settings that all need to be enabled. Choose one of conflicting alternatives, such as Atuin package selection or comin confirmation mode. Examples using the NixOS 25.05 resolver API apply only to the pinned Pis; the default template targets the stable x86_64 release.

| File | Purpose |
| --- | --- |
| `default.nix` | Host entry point, confirmation and reboot examples |
| `configuration.nix` | Common settings, shell aliases and functions, packages, primary user, GC and service overrides |
| `boot.nix` | Boot profile and hardware imports, kernel, loader and serial-console examples |
| `network.nix` | Network profile selection, static addressing and Pi alternatives |
| `firewall.nix` | Backend selection and additive or replacement port policies |
| `hardware-configuration.nix` | Placeholder to replace with the target's real hardware and filesystem configuration |

To create a real host, copy this directory to `hosts/<hostname>`, replace the hardware file, choose exactly one boot profile and one network profile, and adjust the interface names and addresses. Boot and network profile selection are independent. The `192.0.2.0/24` addresses and `example.org` names are documentation placeholders. Replace the example SSH public key if using that assignment. The shared user module already supplies the fleet administrator key. Additional user groups and keys merge with that shared definition.

Register the new host explicitly in `flake.nix`:

```nix
my-host = mkHost {
  hostname = "my-host";
  system = "x86_64-linux";
  mainUser = "admin";
};
```

For the existing Pi UEFI/ACPI setup, use `system = "aarch64-linux"`, select `nixpkgs = nixpkgs-pi` and select the respective `raspberry.nix` imports in both `boot.nix` and `network.nix`. The boot profile preserves the shared pinned kernel and boot defaults; supply the machine's real hardware configuration, firmware setup and any device-specific quirks. A Raspberry network profile alone does not configure Raspberry Pi hardware. Set `system.stateVersion` for the initial installation; the pinned 25.05 setup needs its matching state version. Do not increase it during routine upgrades. See [boot profiles](../../docs/boot.md).

Other upstream settings remain available through their native NixOS paths. For example, changing `services.openssh.ports` controls SSH's service-owned opening, while port 22 in the common firewall list remains separately configured. Opening a port does not enable the corresponding service. See the [option reference](../../docs/options.md), [network profiles](../../docs/network.md) and [reboot behavior](../../docs/reboots.md).

After replacing the placeholders and registering a real host, run `just eval` and inspect its effective configuration with `just config <hostname> nixfleet`. The unregistered template is not a deployable machine and is not included in normal fleet evaluations.
