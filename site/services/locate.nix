{ lib, ... }:

{
  nixfleet.services.locate.enable = lib.mkDefault true;
}
