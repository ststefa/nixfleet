[
  {
    name = "Caddy request hosts are available as a dedicated filter field";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _SYSTEMD_UNIT = "caddy.service";
        message = ''{"logger":"http.log.access","request":{"host":"Example.org:443","client_ip":"192.0.2.10","method":"GET","uri":"/api/items?limit=10","proto":"HTTP/2.0"},"status":200,"size":1234,"duration":0.125}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.caddy.vhost, "example.org")
        assert_eq!(.caddy.log_type, "access")
        assert_eq!(.caddy.request.client_ip, "192.0.2.10")
        assert_eq!(.caddy.request.method, "GET")
        assert_eq!(.caddy.request.uri, "/api/items?limit=10")
        assert_eq!(.caddy.request.path, "/api/items")
        assert_eq!(.caddy.request.protocol, "HTTP/2.0")
        assert_eq!(.caddy.response.status, 200)
        assert_eq!(.caddy.response.size, 1234)
        assert_eq!(.caddy.duration, 0.125)
        assert_eq!(.application.request.host, "Example.org:443")
      ''; }];
    }];
  }
  {
    name = "Invalid Caddy response values do not enter typed fields";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _SYSTEMD_UNIT = "caddy.service";
        message = ''{"request":{"uri":"/health"},"status":"bad","size":-1,"duration":-1}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.caddy.request.path, "/health")
        assert!(!exists(.caddy.response))
        assert!(!exists(.caddy.duration))
        assert_eq!(.application.status, "bad")
      ''; }];
    }];
  }
  {
    name = "Caddy accepts IPv6 and leaves invalid client IPs unindexed";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _SYSTEMD_UNIT = "caddy.service";
        message = ''{"request":{"client_ip":"2001:db8::10","method":"POST"}}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.caddy.request.client_ip, "2001:db8::10")
        assert_eq!(.caddy.request.method, "POST")
      ''; }];
    }];
  }
  {
    name = "Caddy keeps malformed client IPs out of the IP mapping";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _SYSTEMD_UNIT = "caddy.service";
        message = ''{"request":{"client_ip":"invalid","method":"GET"}}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert!(!exists(.caddy.request.client_ip))
        assert_eq!(.caddy.request.method, "GET")
        assert_eq!(.application.request.client_ip, "invalid")
      ''; }];
    }];
  }
  {
    name = "Caddy errors without a request host use the service fallback";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _SYSTEMD_UNIT = "caddy.service";
        message = ''{"level":"error","logger":"tls","msg":"certificate error"}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.caddy.log_type, "error")
        assert_eq!(.caddy.vhost, "caddy")
      ''; }];
    }];
  }
  {
    name = "Caddy HTTP errors are distinguished from access logs";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _SYSTEMD_UNIT = "caddy.service";
        message = ''{"level":"error","logger":"http.log.error","request":{"host":"example.org"}}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.caddy.log_type, "error")
        assert_eq!(.caddy.vhost, "example.org")
      ''; }];
    }];
  }
  {
    name = "JSON is structured without overwriting the journal hostname";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        host = "host-a";
        _SYSTEMD_UNIT = "example.service";
        message = ''{"host":"forged","answer":42}'';
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.host.name, "host-a")
        assert_eq!(.application.answer, 42)
        assert_eq!(.systemd.unit, "example.service")
        assert_eq!(.event.dataset, "system")
      ''; }];
    }];
  }
  {
    name = "Firewall IPs and ports are extracted including IPv6";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        hostname = "router";
        message = "FW-DROP: IN=eth0 OUT=eth1 SRC=2001:db8::1 DST=2001:db8::2 PROTO=TCP SPT=52384 DPT=443";
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.event.dataset, "firewall")
        assert_eq!(.firewall.action, "drop")
        assert_eq!(.firewall.src, "2001:db8::1")
        assert_eq!(.firewall.dport, 443)
        assert_eq!(.firewall.proto, "tcp")
        assert_eq!(.firewall.in, "eth0")
        assert_eq!(.firewall.out, "eth1")
        assert_eq!(.host.name, "router")
      ''; }];
    }];
  }
  {
    name = "Native NixOS refused connection logs are classified as denied firewall events";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _HOSTNAME = "nixos-host";
        SYSLOG_IDENTIFIER = "kernel";
        message = "refused connection: IN=enp1s0 OUT= MAC=00:11:22:33:44:55 SRC=192.0.2.10 DST=192.0.2.20 LEN=60 TOS=0x00 PREC=0x00 TTL=64 ID=42 DF PROTO=TCP SPT=52123 DPT=65123 WINDOW=65535 RES=0x00 SYN URGP=0";
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.event.dataset, "firewall")
        assert_eq!(.firewall.action, "deny")
        assert_eq!(.firewall.src, "192.0.2.10")
        assert_eq!(.firewall.dport, 65123)
        assert_eq!(.firewall.in, "enp1s0")
        assert_eq!(.firewall.out, "")
        assert_eq!(.host.name, "nixos-host")
      ''; }];
    }];
  }
  {
    name = "SSH accept events carry their firewall rule and chain";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _HOSTNAME = "ssh-server";
        SYSLOG_IDENTIFIER = "kernel";
        message = "CHAIN=I ACTION=allow RULE=ssh IN=enp1s0 OUT= MAC=00:11:22:33:44:55 SRC=192.0.2.10 DST=192.0.2.20 LEN=60 PROTO=TCP SPT=59869 DPT=22 SYN";
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.event.dataset, "firewall")
        assert_eq!(.firewall.action, "allow")
        assert_eq!(.firewall.rule, "ssh")
        assert_eq!(.firewall.chain, "I")
        assert_eq!(.host.name, "ssh-server")
        assert_eq!(.firewall.src, "192.0.2.10")
        assert_eq!(.firewall.dport, 22)
        assert!(!exists(.source))
        assert!(!exists(.destination))
        assert!(!exists(.rule))
        assert!(!exists(.network))
        assert!(!exists(.observer))
        assert!(!exists(.event.action))
      ''; }];
    }];
  }
  {
    name = "Explicit action metadata takes precedence over words in a rule name";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields.message = "CHAIN=O ACTION=allow RULE=drop_exception IN= OUT=eth0.42 SRC=2001:db8::10 DST=2001:db8::20 PROTO=TCP SPT=59869 DPT=2222";
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.firewall.action, "allow")
        assert_eq!(.firewall.rule, "drop_exception")
        assert_eq!(.firewall.chain, "O")
        assert_eq!(.firewall.in, "")
        assert_eq!(.firewall.out, "eth0.42")
        assert_eq!(.firewall.src, "2001:db8::10")
        assert_eq!(.firewall.dport, 2222)
      ''; }];
    }];
  }
  {
    name = "Established SSH connections preserve the original IPv4 tuple";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        _HOSTNAME = "ssh-server";
        SYSLOG_IDENTIFIER = "conntrack-established";
        message = " [UPDATE] tcp 6 300 ESTABLISHED src=192.0.2.10 dst=192.0.2.20 sport=59869 dport=22 src=192.0.2.20 dst=192.0.2.10 sport=22 dport=59869 [ASSURED]";
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.event.dataset, "firewall")
        assert_eq!(.firewall.action, "established")
        assert_eq!(.host.name, "ssh-server")
        assert_eq!(.firewall.src, "192.0.2.10")
        assert_eq!(.firewall.sport, 59869)
        assert_eq!(.firewall.dst, "192.0.2.20")
        assert_eq!(.firewall.dport, 22)
        assert_eq!(.firewall.proto, "tcp")
        assert!(!exists(.firewall.in))
        assert!(!exists(.firewall.out))
        assert_eq!(.message, .event.original)
      ''; }];
    }];
  }
  {
    name = "Established SSH connections support IPv6";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        SYSLOG_IDENTIFIER = "conntrack-established";
        message = " [UPDATE] tcp 6 432000 ESTABLISHED src=2001:db8::10 dst=2001:db8::20 sport=59869 dport=2222 src=2001:db8::20 dst=2001:db8::10 sport=2222 dport=59869 [ASSURED]";
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.firewall.action, "established")
        assert_eq!(.firewall.src, "2001:db8::10")
        assert_eq!(.firewall.dst, "2001:db8::20")
        assert_eq!(.firewall.dport, 2222)
      ''; }];
    }];
  }
  {
    name = "Incomplete SSH handshakes are not established connections";
    inputs = [{
      insert_at = "normalize";
      type = "log";
      log_fields = {
        SYSLOG_IDENTIFIER = "conntrack-established";
        message = " [UPDATE] tcp 6 60 SYN_RECV src=192.0.2.10 dst=192.0.2.20 sport=59869 dport=22";
      };
    }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.event.dataset, "system")
        assert!(!exists(.firewall.action))
      ''; }];
    }];
  }
  {
    name = "Malformed application JSON remains searchable as text";
    inputs = [{ insert_at = "normalize"; type = "log"; log_fields.message = "{broken"; }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert_eq!(.message, "{broken")
        assert!(exists(.error.message))
        assert_eq!(.event.dataset, "system")
      ''; }];
    }];
  }
  {
    name = "Invalid firewall addresses do not poison IP mappings";
    inputs = [{ insert_at = "normalize"; type = "log"; log_fields.message = "FW-DROP: SRC=invalid DST=192.0.2.2 PROTO=UDP"; }];
    outputs = [{
      extract_from = "normalize";
      conditions = [{ type = "vrl"; source = ''
        assert!(!exists(.firewall.src))
        assert!(exists(.firewall.error))
        assert_eq!(.event.dataset, "firewall")
      ''; }];
    }];
  }
]
