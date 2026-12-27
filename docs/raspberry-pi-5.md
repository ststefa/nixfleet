# Keeping a compatible NixOS release on Raspberry Pi

The Raspberry Pi hosts in this fleet boot from USB SSDs with UEFI/ACPI. Their host definitions select NixOS 25.05 for compatibility, using the `nixpkgs-25-05` input. Routine fleet updates leave the base and kernel pinned. Individual packages selected from unstable can still change.

Keep the [boot profile](../modules/boot/raspberry.nix) and host-specific storage settings together. Before experimenting with a newer kernel, record the installed firmware and UEFI settings and prepare a recovery path. The repository alone cannot reconstruct the firmware configuration.

See [raspi-u5mi](../hosts/raspi-u5mi/), [raspi-5zhd](../hosts/raspi-5zhd/) and [wireless credentials](secrets.md#wi-fi-enrollment).
