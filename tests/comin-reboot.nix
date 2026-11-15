{ pkgs }:

pkgs.runCommand "nixfleet-comin-reboot-tests" {
  nativeBuildInputs = [ pkgs.bash pkgs.python3 pkgs.jq pkgs.shellcheck ];
} ''
  cp -R ${./.} tests
  mkdir -p scripts
  cp ${../scripts/status.py} scripts/status.py
  mkdir -p modules/services
  cp ${../modules/services/comin-reboot.sh} modules/services/comin-reboot.sh
  cp ${../modules/services/secrets-link.sh} modules/services/secrets-link.sh
  cp ${../modules/services/secrets-activation-log.sh} modules/services/secrets-activation-log.sh
  shellcheck modules/services/comin-reboot.sh
  shellcheck modules/services/secrets-link.sh
  shellcheck modules/services/secrets-activation-log.sh
  PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests -v
  touch "$out"
''
