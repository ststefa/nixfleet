{ config, lib, ... }:

{
  options.nixfleet.common.packages = {
    include = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Common system package set before exclusions.";
    };
    exclude = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Packages excluded from the common system package set.";
    };
  };

  config.environment.systemPackages = lib.subtractLists config.nixfleet.common.packages.exclude
    config.nixfleet.common.packages.include;
}
