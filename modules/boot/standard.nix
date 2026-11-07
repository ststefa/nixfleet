{ lib, ... }:

{
  imports = [ ./common.nix ];

  boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;
}
