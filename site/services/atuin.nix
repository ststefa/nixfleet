{ lib, ... }:

{
  nixfleet.services.atuin = {
    enable = lib.mkDefault true;
    flags = lib.mkDefault [ "--disable-up-arrow" ];
  };

  nixfleet.services.atuin.settings = lib.mapAttrsRecursive (_: lib.mkDefault) {
    update_check = false;
    sync_address = "http://blubox.heldenzeit.net:8888";
    auto_sync = true;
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
    daemon.enabled = true;
    search.filters = [ "global" "session" "host" ];
    ui.columns = [
      "duration"
      { type = "time"; width = 7; }
      { type = "host"; width = 9; }
      "command"
    ];
  };
}
