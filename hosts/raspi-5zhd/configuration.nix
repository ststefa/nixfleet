# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, unstable, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot = {
    # https://nixos.wiki/wiki/NixOS_on_ARM/Raspberry_Pi_5
    kernelPackages = pkgs.linuxPackages_rpi4;
    # Attempt standard kernel
    #kernelPackages = pkgs.linuxPackages;
    #kernelPackages = pkgs.linuxPackages_latest;
    # https://github.com/NixOS/nixpkgs/blob/master/pkgs/applications/networking/cluster/k3s/docs/CLUSTER_UPKEEP.md#raspberry-pi-not-working
    kernelParams = [
      "cgroup_enable=cpuset"
      "cgroup_memory=1"
      "cgroup_enable=memory"
      "rootdelay=10" # suggested by ChatGPT
      "usb-storage.quirks=152d:0578:u" # use safer ssd mode
    ];
    loader = {
      timeout = 2;
      efi.canTouchEfiVariables = false;
      systemd-boot.enable = true;
      systemd-boot.configurationLimit = 10;
      # This is only in unstable as of 2027-10-08
      #systemd-boot.bootCounting = {
      #  enable = true;
      #  tries = 1;
      #};
    };
    # suggested by ChatGPT
    initrd.availableKernelModules = [
      "xhci_pci"     # USB 3 controller
      "xhci_hcd"
      "uas"          # USB Attached SCSI
      "usb_storage"  # fallback
      "sd_mod"       # SCSI disk
    ];
  };

  networking.hostName = "raspi-5zhd";
  networking.domain = "heldenzeit.net";

  networking.useNetworkd = true;
  networking.dhcpcd.enable = false;
  systemd.network = {
    enable = true;
    networks.end0 = {
      matchConfig.Name = "end0";
      networkConfig = {
        DHCP = "ipv4";
        IPv6AcceptRA = true;
      };
      linkConfig = {
        # make routing on this interface a dependency for network-online.target
        #RequiredForOnline = "routable";
        # The default 1500 causes ssh connections to hang upon initialization, reason not understood, maybe https://unix.stackexchange.com/questions/722954/ssh-stuck-at-expecting-ssh2-msg-kex-ecdh-reply
        MTUBytes = 1400;
      };
    };
    #networks.wlan0 = {
    #  matchConfig.Name = "wlan0";
    #  networkConfig = {
    #    DHCP = "ipv4";
    #    IPv6AcceptRA = true;
    #  };
    #  linkConfig = {
    #    RequiredForOnline = "routable";
    #  };
    #};
    # Does not put link down
    #links.wlan0.enable = false;
  };

  # wireless over systemd not figured out yet
  networking.wireless = {
    enable = true;
    secretsFile = "/etc/wireless-secrets.conf";
    networks = {
      "Huuskontor" = {
        pskRaw = "ext:psk";
      };
    };
  };


  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
        22
        80
        443
        6443 # k3s
        9103 # collectd
      ];
      allowedUDPPorts = [
        8472 # k3s, flannel
      ];
  };

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_GB.UTF-8";

  console = {
    font = "Lat2-Terminus16";
    keyMap = "de";
    useXkbConfig = false; # use xkb.options in tty.
  };

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.hd5z = {
    isNormalUser = true;
    group = "hd5z";
    extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
    ];
    #packages = with pkgs; [
    #  tree
    #];
  };
  users.groups.hd5z = { };

  # Enable the Flakes feature and the accompanying new nix command-line tool
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  #nixpkgs.config.allowUnfreePredicate = pkg: true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    acl
    at
    unstable.atuin
    age
    bat
    bc
    borgbackup
    conntrack-tools
    curl
    dnsutils
    ethtool
    file
    findutils # GNU find, locate, updatedb, xargs
    fswatch
    fzf
    gcc
    git
    git-crypt
    git-agecrypt
    gnumake
    httpie
    iftop
    iotop
    iperf
    iptraf-ng
    iptstate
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
    pstree
    psmisc
    pv
    python313
    ripgrep
    rsync
    sipcalc # nice cli for subnet calculation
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
    yq
    yazi
    zip
    zstd
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  security.sudo = {
    extraConfig = ''
      # Keep auth for this many minutes
      Defaults timestamp_timeout=60
      '';
    wheelNeedsPassword = false; # This should really be left at its default (true)
  };

  services.openssh = {
    enable = true;
    settings.X11Forwarding = true;
  };
  services.collectd = {
    enable = true;
    #autoLoadPlugin = true; not required
    buildMinimalPackage = true; # Required since 25.11 because it pulls varnish which is marked insecure
    extraConfig = lib.mkAfter ''
      Interval 30
      Hostname "${config.networking.hostName}.${config.networking.domain}"
      '';
    plugins = {
      cpu = ''
        ReportByCpu false
        ReportByState true
        ValuesPercentage true
        ReportNumCpu true'';
      cpufreq = "";
      df = ''
        ReportByDevice true
        ReportInodes true
        ValuesAbsolute true
        ValuesPercentage true'';
      disk = "";
      interface = ''
        Interface "lo"
        Interface "sit0"
        IgnoreSelected true'';
      irq = "";
      load = "ReportRelative true";
      memory = ''
        ValuesAbsolute true
        ValuesPercentage true'';
      sensors = ''
        SensorConfigFile "/etc/sensors3.conf"'';
      write_prometheus = "Port 9103";
    };
  };
  services.locate = {
    enable = true;
  };
  services.resolved = {
    enable = true;
    dnssec = "allow-downgrade";
    # Since 26.05:
    #settings.Resolve.DNSSEC = "allow-downgrade";
  };

  systemd.services.collectd.requires = ["network-online.target"]; # unnecessary, just to prevent nix eval warning
  systemd.services.collectd.after = ["network-online.target"];

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # Pi specific stuff
  # https://git.christophhollizeck.dev/Daholli/nixos-config/pulls/10/files#diff-17a95fc4674a4945f5611622072f48d68eb24433
  #raspberry-pi-nix.board = "bcm2712";
  # Generates config.txt
  #hardware = {
  #  raspberry-pi = {
  #    config = {
  #      all = {
  #        base-dt-params = {
  #          BOOT_UART = {
  #            value = 1;
  #            enable = true;
  #          };
  #          uart_2ndstage = {
  #            value = 1;
  #            enable = true;
  #          };
  #        };
  #        dt-overlays = {
  #          disable-bt = {
  #            enable = true;
  #            params = { };
  #          };
  #        };
  #      };
  #    };
  #  };
  #};

  # atuin for NixOS 25.05
  programs.bash.interactiveShellInit = ''
    eval "$(${pkgs.atuin}/bin/atuin init bash --disable-up-arrow)"
  '';
  environment.etc."atuin/config.toml" = {
    source = (pkgs.formats.toml {}).generate "atuin-config" {
      update_check = false;
      sync_address = "http://blubox.heldenzeit.net:8888";
      auto_sync = true;
      sync_frequency = "0";
      filter_mode = "host";
      style = "compact";
      enter_accept = true;
      show_help = false;
      show_tabs = false;
      prefers_reduced_motion = true;
      keys = {
        scroll_exits = false;
        exit_past_line_start = false;
        accept_past_line_end = false;
      };
      sync.records = true;
      daemon = {
        enabled = true;
        autostart = true;
        sync_frequency = 30;
      };
      search.filters = [ "global" "session" "host" ];
      ui.columns = [
        "duration"
        { type = "time"; width = 7; }
        { type = "host"; width = 9; }
        "command"
      ];
    };
  };
  environment.sessionVariables.ATUIN_CONFIG_DIR = "/etc/atuin";

  # Much nicer since NixOS 26.05
  #programs.atuin = {
  #  enable = true;
  #  enableBashIntegration = true;
  #  flags = [
  #    "--disable-up-arrow"
  #  ];
  #  settings = {
  #    # Updates and synchronization
  #    update_check = false;
  #    sync_address = "http://blubox.heldenzeit.net:8888";
  #    auto_sync = true;
  #    sync_frequency = "1m";
  #    # Search behavior
  #    filter_mode = "host";
  #    style = "compact";
  #    enter_accept = true;
  #    search_mode = "daemon-fuzzy";
  #    search = {
  #      frequency_score_multiplier = 1.0;
  #      recency_score_multiplier = 2.0;
  #      frecency_score_multiplier = 1.0;
  #    };
  #    # Interface
  #    show_help = false;
  #    show_tabs = false;
  #    prefers_reduced_motion = true;
  #    # Keyboard behavior
  #    keys = {
  #      scroll_exits = false;
  #      exit_past_line_start = false;
  #      accept_past_line_end = false;
  #    };
  #    # Sync v2
  #    sync.records = true;
  #    # Daemon
  #    daemon = {
  #      enabled = true;
  #      autostart = false;
  #      systemd_socket = true;
  #      sync_frequency = 60;
  #    };
  #    # Search filters
  #    search.filters = [
  #      "global"
  #      "session"
  #      "host"
  #    ];
  #    # Search result columns
  #    ui.columns = [
  #      "duration"
  #      {
  #        type = "time";
  #        width = 7;
  #      }
  #      {
  #        type = "host";
  #        width = 9;
  #      }
  #      "command"
  #    ];
  #  };
  #};

  system.stateVersion = "25.05";

  system.autoUpgrade = {
    enable = true;
    persistent = true;
    allowReboot = true;
  };

  nix.gc = {
    automatic = true;
    persistent = true;
    options = "--delete-older-than 7d";
  };

  # Does not work
  #pkgs.callPackage ./hello.nix { };
}
