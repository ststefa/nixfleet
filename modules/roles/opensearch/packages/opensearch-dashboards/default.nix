{ pkgs }:

# Keep Dashboards aligned with the backend until Nixpkgs ships a matching pair.
pkgs.opensearch-dashboards.overrideAttrs (_: {
  version = "3.5.0";
  src = pkgs.fetchurl {
    url = "https://artifacts.opensearch.org/releases/bundle/opensearch-dashboards/3.5.0/opensearch-dashboards-3.5.0-linux-x64.tar.gz";
    hash = "sha512-5aV1U5m/3pk64EXnevvoEgTHoIFWggAnZBTk9mHK6wGLe0eLaPTp/G0yuj2Y0FbbwBB1V/+gZaoMnb1sKkYc3g==";
  };
})
