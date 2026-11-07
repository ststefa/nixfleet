{
  imports = [ ./configuration.nix ];

  # Comin is always enabled by the fleet; manual confirmation is the default.
  # nixfleet.services.comin.deployConfirmer.mode = "without";
  # Or use delayed automatic confirmation instead:
  # nixfleet.services.comin.deployConfirmer = {
  #   mode = "auto";
  #   autoconfirm_duration = 60;
  # };
  # nixfleet.services.comin.deployConfirmer.mode = "manual";

  # Disable automatic reboots, or schedule their eligibility check.
  # nixfleet.services.comin.reboot.enable = false;
  # nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
  # A null schedule selects the default immediate check.
  # nixfleet.services.comin.reboot.at = null;
}
