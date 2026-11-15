{ lib, ... }:

{
  # Apply the site exception to explicit and generated DHCP networks.
  options.systemd.network.networks = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      config.networkConfig.DNSSECNegativeTrustAnchors = lib.mkDefault [ "nom.cx" ];
    });
  };

  config.nixfleet.common.network = {
    domain = lib.mkDefault "heldenzeit.net";
  };
}
