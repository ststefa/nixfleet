{ lib, ... }:

{
  nixfleet.services.secrets = {
    enable = lib.mkDefault true;
    address = lib.mkDefault "https://bao.heldenzeit.net";
  };
}
