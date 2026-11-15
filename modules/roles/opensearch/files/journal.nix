{ pkgs }:
{
  type = "journald";
  journalctl_path = "${pkgs.systemd}/bin/journalctl";
  current_boot_only = false;
  since_now = false;
  # Avoid feeding errors from the logging pipeline back into itself.
  exclude_units = [ "vector.service" "opensearch.service" "opensearch-dashboards.service" ];
}
