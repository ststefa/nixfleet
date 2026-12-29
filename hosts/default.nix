let
  hosts = [
    "wy-elo2"
    "wy-q1rs"
    "wy-lsv6"
    "raspi-u5mi"
    "raspi-5zhd"
  ];
in
builtins.listToAttrs (map (hostname: {
  name = hostname;
  value = import (./. + "/${hostname}/host.nix");
}) hosts)
