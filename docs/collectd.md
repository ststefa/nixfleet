# Monitoring with collectd

Collectd gathers host metrics and exposes them for Prometheus on TCP port 9103. The [site policy](../site/services/collectd.nix) selects the shared plugins. Add a machine-specific plugin in the host configuration.

The [service module](../modules/services/collectd.nix) also manages the firewall allowance. If the endpoint changes, keep the listener, firewall rule and Prometheus scrape target aligned.

When metrics disappear, check `systemctl status collectd` and test the endpoint locally before checking [network access](network.md) from the scraper.
