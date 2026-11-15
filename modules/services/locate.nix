{ lib, ... }:

{
  # Option aliases: ../../docs/module-options.md#native-options-and-aliases
  imports = [
    (lib.mkAliasOptionModule
      [ "nixfleet" "services" "locate" "enable" ]
      [ "services" "locate" "enable" ])
  ];
}
