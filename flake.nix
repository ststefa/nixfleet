{
  description = "Nixfleet NixOS host configurations";

  inputs = {
    # Fleet-wide NixOS release; change this and Home Manager together when upgrading.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # Individual packages can follow unstable without changing the host release.
    # In a host module: { pkgs, unstable, ... }: {
    #   environment.systemPackages = [ pkgs.hello unstable.atuin ];
    # }
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Raspberry Pi hosts retain this 25.05 revision for hardware compatibility.
    nixpkgs-25-05.url = "github:NixOS/nixpkgs/ac62194c3917d5f474c1a844b6fd6da2db95077d";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Match Home Manager to the Raspberry Pi hosts' pinned NixOS release.
    home-manager-25-05 = {
      url = "github:nix-community/home-manager/release-25.05";
      inputs.nixpkgs.follows = "nixpkgs-25-05";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    comin = {
      url = "github:nlewo/comin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ nixpkgs-unstable, ... }:
  let
    # Import the explicitly registered hosts and their per-host settings.
    hosts = import ./hosts;
    # Keep Nixpkgs and Home Manager on matching releases. Most hosts use the latest release;
    # Raspberry Pi hosts remain on 25.05 for hardware compatibility.
    releases = {
      "26.11" = { nixpkgs = inputs.nixpkgs; home-manager = inputs.home-manager; };
      "25.05" = { nixpkgs = inputs.nixpkgs-25-05; home-manager = inputs.home-manager-25-05; };
    };
    mkHost = { hostname, system, mainUser, release ? "26.11" }:
      let
        inherit (releases.${release}) nixpkgs home-manager;
      in
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs mainUser hostname;
          unstable = nixpkgs-unstable.legacyPackages.${system};
        };
        modules = [
          home-manager.nixosModules.home-manager

          ./modules/common/firewall.nix
          ./modules/common/nix.nix
          ./modules/common/regional.nix
          ./modules/common/shell.nix
          ./modules/common/sudo.nix
          ./modules/common/users.nix

          ./modules/services/atuin.nix
          ./modules/services/caddy.nix
          ./modules/services/collectd.nix
          ./modules/services/comin.nix
          ./modules/services/locate.nix
          ./modules/services/openssh.nix
          ./modules/services/resolved.nix
          ./modules/services/secrets.nix

          ./modules/roles/opensearch
          ./modules/roles/incus

          ./site/site-defaults.nix

          (./hosts + "/${hostname}/configuration.nix")
        ];
      };
  in {
    checks = inputs.nixpkgs.lib.genAttrs [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ] (system:
      let
        pkgs = inputs.nixpkgs.legacyPackages.${system};
      in {
        firewall = import ./tests/firewall.nix { inherit pkgs; nixpkgs = inputs.nixpkgs; };
        incus = import ./tests/incus.nix { inherit pkgs; nixpkgs = inputs.nixpkgs; };
        comin-reboot = import ./tests/comin-reboot.nix { inherit pkgs; };
      } // inputs.nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
        logging = import ./modules/roles/opensearch/tests { inherit pkgs; nixpkgs = inputs.nixpkgs; };
      });

    nixosConfigurations = builtins.mapAttrs
      (hostname: host: mkHost (host // { inherit hostname; }))
      hosts;
  };
}
