{
  imports = [ ./configuration.nix ];

  # Comin is always enabled; deployments proceed without confirmation by default.
  # Require manual confirmation on this host:
  # nixfleet.services.comin.deployConfirmer.mode = "manual";
  # Or use delayed automatic confirmation instead:
  # nixfleet.services.comin.deployConfirmer = {
  #   mode = "auto";
  #   autoconfirm_duration = 60;
  # };
  # To explicitly select the fleet default:
  # nixfleet.services.comin.deployConfirmer.mode = "without";

  # Disable automatic reboots, or schedule their eligibility check.
  # nixfleet.services.comin.reboot.enable = false;
  # nixfleet.services.comin.reboot.at = "*-*-* 04:00:00";
  # A null schedule selects the default immediate check.
  # nixfleet.services.comin.reboot.at = null;
}
