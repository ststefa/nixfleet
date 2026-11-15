{ pkgs, nixpkgs }:

let
  mkRole = role: (nixpkgs.lib.nixosSystem {
    system = pkgs.stdenv.hostPlatform.system;
    specialArgs = { mainUser = "logging-test"; inputs = { inherit nixpkgs; }; };
    modules = [
      ../.
      { nixfleet.roles.opensearch.${role}.enable = true; }
      { nixfleet.roles.opensearch.client.endpoint = "collector.example.org:6000"; }
      (nixpkgs.lib.optionalAttrs (role == "server") {
        nixfleet.roles.opensearch.server = {
          oidc = {
            enable = true;
            discoveryUrl = "https://identity.example.org/.well-known/openid-configuration";
            scopes = [ "openid" "groups" ];
            groups = { admin = "test_admin"; user = "test_user"; guest = "test_guest"; };
          };
          dashboards.publicUrl = "https://logging.example.org";
        };
      })
    ];
  }).config;
  server = mkRole "server";
  client = mkRole "client";
  toml = pkgs.formats.toml { };
  testSecret = pkgs.writeText "vector-test-secret.json" (builtins.toJSON { password = "build-time-validation-placeholder"; });
  serverConfig = toml.generate "logging-server-test.toml"
    (nixpkgs.lib.recursiveUpdate server.services.vector.settings {
      secret.backend.path = toString testSecret;
      tests = import ./vector.nix;
    });
  clientConfig = toml.generate "logging-client-test.toml" client.services.vector.settings;
in
pkgs.runCommand "nixfleet-logging-tests" {
  nativeBuildInputs = [ pkgs.vector pkgs.shellcheck pkgs.jq (pkgs.python3.withPackages (p: [ p.bcrypt ])) ];
} ''
  ca_file=$(jq -r '.config.dynamic.authc.openid.http_authenticator.config.openid_connect_idp.pemtrustedcas_filepath' \
    ${server.systemd.services.opensearch-config.environment.SECURITY_CONFIG})
  ${pkgs.jre_headless}/bin/keytool -printcert -file "$ca_file" > /dev/null
  vector validate --no-environment --resolve-secrets ${serverConfig}
  vector validate --no-environment ${clientConfig}
  vector test ${serverConfig}
  shellcheck ${../files/bootstrap.sh} ${../files/provision.sh}
  export BOOTSTRAP_DIR="$TMPDIR/credentials"
  mkdir -m 0700 "$BOOTSTRAP_DIR"
  umask 077
  python3 ${../files/bootstrap.py}
  sha256sum "$BOOTSTRAP_DIR"/* > before.sha256
  python3 ${../files/bootstrap.py}
  sha256sum --check before.sha256
  touch "$out"
''
