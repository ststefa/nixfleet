{ config, lib, pkgs, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "wy-q1rs-live";
  networking.networkmanager.enable = lib.mkForce false;
  networking.useDHCP = true;
  time.timeZone = "Europe/Berlin";

  boot.kernelParams = [
    "console=tty0"
    "console=ttyS0,115200n8"
  ];
  boot.loader.timeout = lib.mkForce 5;
  boot.zfs.forceImportRoot = false;

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "prohibit-password";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
  ];

  # Use the standard installer's local login and passwordless sudo in this live session.
  # Do not import the installed host configuration or its Disko layout here.
  swapDevices = lib.mkForce [ ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  image.baseName = lib.mkForce "nixfleet-wy-q1rs-live";
  isoImage = {
    volumeID = "NIXFLEET_LIVE";
    forceTextMode = true;

    # Proxmox GRUB can load this file directly without an EFI boot-menu change.
    contents = [
      {
        source = pkgs.writeText "nixfleet-live.cfg" ''
          serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
          terminal_input console serial
          terminal_output console serial
          search --no-floppy --label NIXFLEET_LIVE --set=root
          echo 'Starting the Nixfleet live environment; no automatic installation.'
          linux /boot/${config.boot.kernelPackages.kernel}/${config.system.boot.loader.kernelFile} init=${config.system.build.toplevel}/init ${toString config.boot.kernelParams}
          initrd /boot/${config.system.build.initialRamdisk}/${config.system.boot.loader.initrdFile}
          boot
        '';
        target = "/boot/nixfleet-live.cfg";
      }
    ];
  };
}
