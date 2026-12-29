{ lib, ... }:

# Shared OpenBao settings for Incus hosts; individual hosts can override them.
{
  nixfleet.roles.incus = {
    oidcIssuer = lib.mkDefault "https://bao.heldenzeit.net/v1/identity/oidc/provider/incus";
    oidcClientId = lib.mkDefault "vdTUXEAN7w4quCc6qhmcU7ZBi4yjVyyZ";
    oidcScopes = lib.mkDefault [ "openid" "incus" "groups" ];
    oidcClaim = lib.mkDefault "preferred_username";
    adminGroup = lib.mkDefault "ics_admin";
    userGroup = lib.mkDefault "ics_user";
    guestGroup = lib.mkDefault "ics_guest";
  };
}
