[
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
        assert_eq!(.event.action, "drop")
        assert_eq!(.source.ip, "2001:db8::1")
        assert_eq!(.destination.port, 443)
        assert_eq!(.network.transport, "tcp")
        assert_eq!(.observer.hostname, "router")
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
        assert!(!exists(.source.ip))
        assert!(exists(.error.message))
        assert_eq!(.event.dataset, "firewall")
      ''; }];
    }];
  }
]
