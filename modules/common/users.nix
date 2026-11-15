{ mainUser, ... }:

{
  users.users.${mainUser} = {
    isNormalUser = true;
    group = mainUser;
    extraGroups = [ "wheel" ];
  };

  users.groups.${mainUser} = { };
}
