{
  description = "Nixfleet NixOS host configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-pi.url = "github:NixOS/nixpkgs/ac62194c3917d5f474c1a844b6fd6da2db95077d";
    # pinned to current hudson state (2026-10)
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/31ecbaca1bdefa45dffc409f0250bd8039ea0010";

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
          ./modules/common/boot.nix
          ./modules/common/nix.nix
          ./modules/common/network.nix
          ./modules/common/firewall.nix
          ./modules/common/sudo.nix
          ./modules/common/timeZone.nix
          ./modules/common/i18n.nix
          ./modules/common/console.nix
          ./modules/common/users.nix
          ./modules/services/comin.nix
          ./modules/services/atuin.nix
          ./modules/services/collectd.nix
          ./modules/services/openssh.nix
          ./modules/services/locate.nix
          ./modules/services/resolved.nix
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
        comin-reboot = pkgs.runCommand "nixfleet-comin-reboot-tests" {
          nativeBuildInputs = [ pkgs.bash pkgs.python3 pkgs.jq pkgs.shellcheck ];
        } ''
          cp -R ${./tests} tests
          mkdir -p modules/services
          cp ${./modules/services/comin-reboot.sh} modules/services/comin-reboot.sh
          shellcheck modules/services/comin-reboot.sh
          PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests -v
          touch "$out"
        '';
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
