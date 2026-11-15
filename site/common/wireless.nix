{ config, lib, ... }:

{
  config = lib.mkIf config.networking.wireless.enable {
    networking.wireless.networks."Huuskontor".pskRaw = lib.mkDefault "ext:psk";

    nixfleet.services.secrets = {
      secrets.huuskontor = {
        path = lib.mkDefault "kv/data/nixfleet/shared/huuskontor";
        destination = lib.mkDefault "/etc/wireless-secrets.conf";
        template = lib.mkDefault "psk={{ .psk }}\n";
      };
    };
  };
}
