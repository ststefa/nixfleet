{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    ./firewall-rules.nix
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "firewall" "enable" ]
      [ "networking" "firewall" "enable" ])
    (lib.mkAliasOptionModule
      [ "nixfleet" "common" "firewall" "nftables" "enable" ]
      [ "networking" "nftables" "enable" ])
  ];

  nixfleet.common.firewall = {
    enable = lib.mkDefault true;
    nftables.enable = lib.mkDefault true;
  };
}
