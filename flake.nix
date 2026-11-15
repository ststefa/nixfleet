{
  description = "Nixfleet NixOS host configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-pi.url = "github:NixOS/nixpkgs/ac62194c3917d5f474c1a844b6fd6da2db95077d";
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

  outputs = inputs@{ nixpkgs-pi, nixpkgs-unstable, ... }:
  let
    mkHost = { hostname, system, mainUser, nixpkgs ? inputs.nixpkgs }:
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs mainUser hostname;
          unstable = nixpkgs-unstable.legacyPackages.${system};
        };
        modules = [
          ./modules/common/nix.nix
          ./modules/common/shell.nix
          ./modules/common/firewall.nix
          ./modules/common/regional.nix
          ./modules/common/users.nix
          ./modules/common/sudo.nix
          ./modules/services/resolved.nix
          ./modules/services/openssh.nix
          ./modules/services/comin.nix
          ./modules/services/atuin.nix
          ./modules/services/collectd.nix
          ./modules/services/locate.nix
          ./modules/services/secrets.nix
          ./modules/roles/opensearch
          ./site/site-defaults.nix
          (./hosts + "/${hostname}/default.nix")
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

      raspi-u5mi = mkHost {
        hostname = "raspi-u5mi";
        system = "aarch64-linux";
        mainUser = "miu5";
        nixpkgs = nixpkgs-pi;
      };

      raspi-5zhd = mkHost {
        hostname = "raspi-5zhd";
        system = "aarch64-linux";
        mainUser = "hd5z";
        nixpkgs = nixpkgs-pi;
      };
    };
  };
}
