{ inputs, unstable, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./boot.nix
    ./hardware-configuration.nix
    ./network.nix
    ./firewall.nix
    ./disk-config.nix
    ./data-disk.nix
    ./logging.nix
  ];

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
  ];

  # Keep the OS on stable while using the existing newer Atuin pin.
  nixfleet.services.atuin.package = unstable.atuin;

  system.stateVersion = "26.05";

  # comin manages system-generation retention.
}
