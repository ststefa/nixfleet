{ lib, ... }:

let
  nativeSettings = lib.versionAtLeast lib.trivial.release "26.05";
in
{
  # Follow the native option names on each supported NixOS release.
  nixfleet.services.resolved = {
    enable = lib.mkDefault true;
  } // (if nativeSettings then {
    settings.Resolve.DNSSEC = lib.mkDefault "allow-downgrade";
  } else {
    dnssec = lib.mkDefault "allow-downgrade";
  });
}
