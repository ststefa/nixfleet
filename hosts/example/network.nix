{
  imports = [
    ../../modules/network/standard.nix
    # For a Pi, replace the import above rather than importing both profiles:
    # ../../modules/network/raspberry.nix
  ];

  # Common network controls retain native option names.
  # nixfleet.common.network.domain = "example.net";
  # nixfleet.common.network.dhcpcd.enable = false;

  # DNSSEC exceptions belong to the interface's networkConfig on both releases.
  # All networkd units inherit nom.cx; retain it when replacing the default list.
  # systemd.network.networks.enp1s0.networkConfig.DNSSECNegativeTrustAnchors = [ "nom.cx" "example.net" ];

  # Static IPv4 alternative for the standard profile: use this complete block.
  # IPv6 router advertisements remain enabled unless overridden separately.
  # systemd.network.networks.enp1s0 = {
  #   networkConfig = {
  #     DHCP = "no";
  #     Gateway = "192.0.2.1";
  #     DNS = [ "192.0.2.53" ];
  #   };
  #   address = [ "192.0.2.10/24" ];
  # };

  # Match another Ethernet interface without adding a competing network unit.
  # systemd.network.networks.enp1s0.matchConfig.Name = "enp2s0";

  # Raspberry profile alternatives; use only with the profile selected above.
  # systemd.network.networks.end0.linkConfig.MTUBytes = 1450;
  # systemd.network.networks.end0.networkConfig.DNSSECNegativeTrustAnchors = [ "nom.cx" "example.net" ];
  # networking.wireless.enable = false;
  # Add an explicit wlan0 unit if this Pi needs one, as U5MI does:
  # systemd.network.networks.wlan0 = {
  #   matchConfig.Name = "wlan0";
  #   networkConfig = {
  #     DHCP = "ipv4";
  #     IPv6AcceptRA = true;
  #   };
  #   linkConfig.RequiredForOnline = "no";
  # };
}
