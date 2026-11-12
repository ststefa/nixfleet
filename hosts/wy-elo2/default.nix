{ lib, ... }:

{
  imports = [ ./configuration.nix ];

  nixfleet.services.comin.deployConfirmer.mode = "manual";
}
