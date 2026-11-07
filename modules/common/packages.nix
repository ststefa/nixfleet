{ config, lib, pkgs, ... }:

{
  options.nixfleet.common.packages.exclude = lib.mkOption {
    type = lib.types.listOf lib.types.package;
    default = [ ];
    description = "Packages excluded from the common system package set.";
  };

  config.environment.systemPackages = lib.subtractLists config.nixfleet.common.packages.exclude
    (with pkgs; [
      acl
      age
      at
      bat
      bc
      borgbackup
      conntrack-tools
      curl
      dnsutils
      efibootmgr
      ethtool
      file
      findutils
      fswatch
      fzf
      gcc
      git
      git-agecrypt
      git-crypt
      gnumake
      httpie
      iftop
      iotop
      iperf
      iptraf-ng
      iptstate
      iw
      jq
      just
      less
      llvm_18
      lm_sensors
      lshw
      lsof
      mlocate
      nethogs
      nftables
      nmap
      parallel
      pciutils
      procps
      psmisc
      pstree
      pv
      python313
      ripgrep
      rsync
      sipcalc
      socat
      strace
      sysstat
      tcpdump
      tcptrack
      tree
      unzip
      usbutils
      vim
      wget
      xz
      yazi
      yq
      zip
      zstd
    ]);
}
