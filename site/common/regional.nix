{ lib, ... }:

{
  nixfleet.common = {
    timeZone = lib.mkDefault "Europe/Berlin";
    i18n.defaultLocale = lib.mkDefault "en_GB.UTF-8";
    console = {
      font = lib.mkDefault "Lat2-Terminus16";
      keyMap = lib.mkDefault "de";
      useXkbConfig = lib.mkDefault false;
    };
  };
}
