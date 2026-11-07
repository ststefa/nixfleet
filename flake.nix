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

  outputs = { nixpkgs, nixpkgs-pi, nixpkgs-unstable, disko, comin, ... }: {
    nixosConfigurations = {
      wy-q1rs = nixpkgs.lib.nixosSystem {
        specialArgs = {
          unstable = nixpkgs-unstable.legacyPackages.x86_64-linux;
        };
        modules = [
          disko.nixosModules.disko
          comin.nixosModules.comin
          { services.comin.package = comin.packages.x86_64-linux.comin; }
          ./hosts/wy-q1rs
        ];
      };

      raspi-u5mi = nixpkgs-pi.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = {
          unstable = nixpkgs-unstable.legacyPackages.aarch64-linux;
        };
        modules = [ ./hosts/raspi-u5mi ];
      };

      raspi-5zhd = nixpkgs-pi.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = {
          unstable = nixpkgs-unstable.legacyPackages.aarch64-linux;
        };
        modules = [ ./hosts/raspi-5zhd ];
      };
    };
  };
}
