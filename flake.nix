{
  description = "Nixfleet NixOS host configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-25-05.url = "github:NixOS/nixpkgs/ac62194c3917d5f474c1a844b6fd6da2db95077d";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager-25-05 = {
      url = "github:nix-community/home-manager/release-25.05";
      inputs.nixpkgs.follows = "nixpkgs-25-05";
    };
    # Workaround for repeated HTTP 504 errors from GitHub API and archive downloads:
    # fetch both updateable Nixpkgs inputs directly through shallow Git clones.
    #nixpkgs.url = "git+https://github.com/NixOS/nixpkgs.git?ref=nixos-26.05&shallow=1";
    #nixpkgs-unstable.url = "git+https://github.com/NixOS/nixpkgs.git?ref=nixos-unstable&shallow=1";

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
    releases = {
      "26.05" = { nixpkgs = inputs.nixpkgs; home-manager = inputs.home-manager; };
      "25.05" = { nixpkgs = inputs.nixpkgs-25-05; home-manager = inputs.home-manager-25-05; };
    };
    mkHost = { hostname, system, mainUser, release ? "26.05" }:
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

          ./site/site-defaults.nix

          (./hosts + "/${hostname}/configuration.nix")
        ];
      };
  in {
    checks = inputs.nixpkgs.lib.genAttrs [
      "aarch64-darwin"
      "x86_64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ] (system:
      let
        pkgs = inputs.nixpkgs.legacyPackages.${system};
      in {
        firewall = import ./tests/firewall.nix { inherit pkgs; nixpkgs = inputs.nixpkgs; };
        comin-reboot = import ./tests/comin-reboot.nix { inherit pkgs; };
      } // inputs.nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
        logging = import ./modules/roles/opensearch/tests { inherit pkgs; nixpkgs = inputs.nixpkgs; };
      });

    nixosConfigurations = {
      wy-elo2 = mkHost {
        hostname = "wy-elo2";
        system = "x86_64-linux";
        mainUser = "2leo";
      };

      wy-q1rs = mkHost {
        hostname = "wy-q1rs";
        system = "x86_64-linux";
        mainUser = "rsq1";
      };

      wy-lsv6 = mkHost {
        hostname = "wy-lsv6";
        system = "x86_64-linux";
        mainUser = "s6lv";
      };

      raspi-u5mi = mkHost {
        hostname = "raspi-u5mi";
        system = "aarch64-linux";
        mainUser = "miu5";
        release = "25.05";
      };

      raspi-5zhd = mkHost {
        hostname = "raspi-5zhd";
        system = "aarch64-linux";
        mainUser = "hd5z";
        release = "25.05";
      };
    };
  };
}
