{ lib, ... }:

let
  # Follow the host's pinned module API, independently of system.stateVersion.
  nativeSettings = lib.versionAtLeast lib.trivial.release "26.05";
in
{
  imports = map (name:
    lib.mkAliasOptionModule
      [ "nixfleet" "services" "resolved" name ]
      [ "services" "resolved" name ]
  ) ([ "enable" ] ++ (if nativeSettings then [ "settings" ] else [ "dnssec" "extraConfig" ]));

  nixfleet.services.resolved = {
    enable = lib.mkDefault true;
  } // (if nativeSettings then {
    settings.Resolve.DNSSEC = lib.mkDefault "allow-downgrade";
    # The internal view of nom.cx does not validate against its public DS chain.
    settings.Resolve.DNSSECNegativeTrustAnchors = lib.mkDefault [ "nom.cx" ];
  } else {
    dnssec = lib.mkDefault "allow-downgrade";
    extraConfig = lib.mkDefault "DNSSECNegativeTrustAnchors=nom.cx";
  });
}
