{ lib, options, ... }:

{
  # Keep user managers around briefly after logout to reduce activation races.
  services.logind = if options.services.logind ? settings then {
    settings.Login.UserStopDelaySec = lib.mkDefault "60s";
  } else {
    extraConfig = lib.mkDefault ''
      UserStopDelaySec=60s
    '';
  };
}
