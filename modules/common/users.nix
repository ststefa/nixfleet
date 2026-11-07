{ mainUser, ... }:

{
  users.users.${mainUser} = {
    isNormalUser = true;
    group = mainUser;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
    ];
  };

  users.groups.${mainUser} = { };
}
