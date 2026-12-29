{ inputs, unstable, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./boot.nix
    ./hardware-configuration.nix
    ./network.nix
    ./disk-config.nix
    ./data-disk.nix
  ];

  # Keep the OS on stable while using the existing newer Atuin pin.
  nixfleet.services.atuin.package = unstable.atuin;

  nixfleet.services.caddy.enable = true;

  nixfleet.roles.incus = {
    enable = false;
    storagePath = "/data/incus";
    bridgeAddress = "10.77.42.1/24";
    managementInterface = "enp1s0";
    managementSubnet = "192.168.11.0/24";
    publicHost = "incus.heldenzeit.net";
    clientCAFile = "/var/lib/caddy/tls/incus.heldenzeit.net/client-ca.pem";
  };

  # Select the installation's initial state version, then keep it on upgrades.
  system.stateVersion = "26.05";
}
