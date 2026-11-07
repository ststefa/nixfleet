# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ./filesystems.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "wy-elo2";
  networking.domain = "heldenzeit.net";

  networking.useDHCP = false;
  networking.dhcpcd.enable = false;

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

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  console = {
    font = "Lat2-Terminus16";
    keyMap = "de";
    useXkbConfig = false; # use xkb.options in tty.
  };

  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  # services.pulseaudio.enable = true;
  # OR
  # services.pipewire = {
  #   enable = true;
  #   pulse.enable = true;
  # };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."2leo" = {
    isNormalUser = true;
    group = "2leo";
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLanTloniTsL7Q6O4y6YKfdhYACjoEuQvANDaCdxRdp steinert@hudson.heldenzeit.net"
    ];
  };
  users.groups."2leo" = { };

  # Enable the Flakes feature and the accompanying new nix command-line tool
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  #nixpkgs.config.allowUnfreePredicate = pkg: true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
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

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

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
    settings.Resolve.DNSSEC = "allow-downgrade";
  };

  systemd.services.collectd.requires = ["network-online.target"]; # unnecessary, just to prevent nix eval warning
  systemd.services.collectd.after = ["network-online.target"];

  environment.sessionVariables.ATUIN_CONFIG_DIR = "/etc/atuin";

  programs.atuin = {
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

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  system.stateVersion = "26.05"; # Did you read the comment?

  system.autoUpgrade = {
    enable = true;
    persistent = true;
    allowReboot = true;
    channel = "https://channels.nixos.org/nixos-26.05";
  };
  
  nix.gc = {
    automatic = true;
    persistent = true;
    dates = "04:00";
  };

  systemd.services.prune-nixos-generations = {
    description = "Prune old NixOS generations, keeping at least 5";

    serviceConfig.Type = "oneshot";

    script = ''
      profile=/nix/var/nix/profiles/system
      cutoff=$(${pkgs.coreutils}/bin/date -d "30 days ago" +%s)

      mapfile -t generations < <(
        ${pkgs.nix}/bin/nix-env \
          --profile "$profile" \
          --list-generations
      )

      count=''${#generations[@]}
      deletions=()

      for ((i = 0; i < count - 5; i++)); do
        read -r generation day time rest <<< "''${generations[i]}"

        # Never remove the current generation
        if [[ "$rest" == *"(current)"* ]]; then
          continue
        fi

        created=$(${pkgs.coreutils}/bin/date -d "$day $time" +%s)

        if ((created < cutoff)); then
          deletions+=("$generation")
        fi
      done

      if ((''${#deletions[@]} > 0)); then
        ${pkgs.nix}/bin/nix-env \
          --profile "$profile" \
          --delete-generations "''${deletions[@]}"
      fi
    '';
  };

  systemd.timers.prune-nixos-generations = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:30";
      Persistent = true;
    };
  };
}

