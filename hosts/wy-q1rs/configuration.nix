{ config, lib, pkgs, unstable, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./disk-config.nix
  ];

  boot = {
    loader = {
      grub = {
        enable = true;
        efiSupport = true;
        device = "nodev";
        configurationLimit = 10;

        extraConfig = ''
          serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
          terminal_input console serial
          terminal_output console serial
        '';
      };

      efi.canTouchEfiVariables = true;
    };

    # Keep local display and serial kernel output; the last console is primary.
    kernelParams = [
      "console=tty0"
      "console=ttyS0,115200n8"
    ];
  };

  networking.hostName = "wy-q1rs";
  networking.domain = "heldenzeit.net";

  networking.useDHCP = false;
  networking.dhcpcd.enable = false;

  networking.nftables.enable = true;

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
        22
        80
        443
        9103 # collectd
      ];
  };

  systemd.network = {
    enable = true;
    networks.enp1s0 = {
      matchConfig.Name = "enp1s0";
      networkConfig = {
        DHCP = "ipv4";
        IPv6AcceptRA = true;
        # The LAN view of nom.cx fails local DNSSEC validation with missing-key.
        DNSSECNegativeTrustAnchors = [ "nom.cx" ];
      };
    };
  };

  security.sudo = {
    enable = true;
    extraConfig = ''
      # Keep auth for this many minutes
      Defaults timestamp_timeout=60
      '';
    wheelNeedsPassword = false;
  };

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_GB.UTF-8";

  console = {
    font = "Lat2-Terminus16";
    keyMap = "de";
    useXkbConfig = false; # use xkb.options in tty.
  };

  users.users."rsq1" = {
    isNormalUser = true;
    group = "rsq1";
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
    ];
  };
  users.groups."rsq1" = { };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  environment.systemPackages = with pkgs; [
    acl
    at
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

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
    settings.X11Forwarding = true;
  };

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
  ];

  systemd.services."serial-getty@ttyS0" = {
    enable = true;
    serviceConfig.ExecStart = [
      ""
      "@${pkgs.util-linux}/sbin/agetty agetty -o '-p -- \\u' -L 115200 - vt220"
    ];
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
    settings.Resolve.DNSSEC = "allow-downgrade";
  };

  systemd.services.collectd.requires = ["network-online.target"]; # unnecessary, just to prevent nix eval warning
  systemd.services.collectd.after = ["network-online.target"];

  environment.sessionVariables.ATUIN_CONFIG_DIR = "/etc/atuin";

  programs.atuin = {
    # Keep the OS on stable while using the existing newer Atuin pin.
    package = unstable.atuin;
    enable = true;
    enableBashIntegration = true;
    flags = [
      "--disable-up-arrow"
    ];
    settings = {
      # Updates and synchronization
      update_check = false;
      sync_address = "http://blubox.heldenzeit.net:8888";
      auto_sync = true;
      sync_frequency = "1m";
      # Search behavior
      filter_mode = "host";
      style = "compact";
      enter_accept = true;
      search_mode = "daemon-fuzzy";
      search = {
        frequency_score_multiplier = 1.0;
        recency_score_multiplier = 2.0;
        frecency_score_multiplier = 1.0;
      };
      # Interface
      show_help = false;
      show_tabs = false;
      prefers_reduced_motion = true;
      # Keyboard behavior
      keys = {
        scroll_exits = false;
        exit_past_line_start = false;
        accept_past_line_end = false;
      };
      # Sync v2
      sync.records = true;
      # Daemon
      daemon = {
        enabled = true;
        autostart = false;
        systemd_socket = true;
        sync_frequency = 60;
      };
      # Search filters
      search.filters = [
        "global"
        "session"
        "host"
      ];
      # Search result columns
      ui.columns = [
        "duration"
        {
          type = "time";
          width = 7;
        }
        {
          type = "host";
          width = 9;
        }
        "command"
      ];
    };
  };

  system.stateVersion = "26.05";

  # Deployments will be managed by comin using the locked flake inputs.
  system.autoUpgrade = {
    enable = false;
    allowReboot = false;
  };

  nix.gc = {
    automatic = true;
    persistent = true;
    dates = "04:00";
  };

  # comin manages system-generation retention.
}
