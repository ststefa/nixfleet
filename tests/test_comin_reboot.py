"""Test the real reboot checker with one shared mock for external commands."""

import copy
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "modules/services/comin-reboot.sh"
NEW, OLD = "/nix/store/new-system", "/nix/store/old-system"
STATUS = {
    "need_to_reboot": True,
    "is_suspended": False,
    "deployer": {
        "is_deploying": False,
        "is_suspended": False,
        "generation_to_deploy": None,
        "deployment": {
            "status": "done", "error_msg": "", "operation": "switch",
            "generation": {"out_path": NEW},
        },
    },
}
LINKS = {
    "/nix/var/nix/profiles/system-profiles/comin": NEW,
    "/run/current-system": NEW,
    "/run/booted-system": OLD,
    f"{NEW}/kernel": "/nix/store/new-kernel/bzImage",
    "/run/booted-system/kernel": "/nix/store/old-kernel/bzImage",
}
MOCK = '''
import json, os, sys
from pathlib import Path
root = Path(os.environ["COMIN_TEST_ROOT"])
command = Path(sys.argv[0]).name
if command == "comin":
    assert sys.argv[1:] == ["status", "--json"]
    counter = root / "counter"
    index = int(counter.read_text()) if counter.exists() else 0
    counter.write_text(str(index + 1))
    statuses = json.loads(os.environ["COMIN_TEST_STATUSES"])
    status = statuses[min(index, len(statuses) - 1)]
    if status is None:
        sys.exit(1)
    print(json.dumps(status))
elif command == "readlink":
    assert sys.argv[1] == "-e"
    target = json.loads(os.environ["COMIN_TEST_LINKS"]).get(sys.argv[2])
    if target is None:
        sys.exit(1)
    print(target)
elif command == "systemctl":
    assert sys.argv[1:] == ["--no-block", "reboot"]
    (root / "reboot").touch()
else:
    assert command == "sleep"
'''


def changed_status(path, value):
    status = copy.deepcopy(STATUS)
    target = status
    *parents, key = path.split(".")
    for parent in parents:
        target = target[parent]
    target[key] = value
    return status


class RebootDecisionTests(unittest.TestCase):
    def run_check(self, status=None, links=None, sequence=None, wait=0):
        # Isolate every scenario, including subtests, so logs and counters cannot leak.
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            mock = root / "mock"
            mock.write_text(f"#!{sys.executable}\n" + MOCK)
            mock.chmod(0o755)
            for command in ["comin", "readlink", "systemctl", "sleep"]:
                (root / command).symlink_to(mock)
            env = {
                **os.environ,
                "PATH": f"{root}:{os.environ['PATH']}",
                "COMIN_TEST_ROOT": str(root),
                "COMIN_TEST_STATUSES": json.dumps(
                    sequence if sequence is not None else [STATUS if status is None else status]
                ),
                "COMIN_TEST_LINKS": json.dumps(LINKS if links is None else links),
                "COMIN_REBOOT_WAIT_SECONDS": str(wait),
            }
            result = subprocess.run(
                [shutil.which("bash"), str(SCRIPT)], env=env,
                capture_output=True, text=True, timeout=10,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return (root / "reboot").exists()

    def test_deployment_states(self):
        cases = [
            (None, None, True),
            ("need_to_reboot", False, True),  # The flag can lag behind the kernel switch.
            ("deployer.deployment.status", "failed", False),
            ("deployer.deployment.error_msg", "activation failed", False),
            ("deployer.deployment.operation", "test", False),
            ("deployer.is_deploying", True, False),
            ("deployer.is_suspended", True, False),
            ("deployer.generation_to_deploy", {"uuid": "next"}, False),
            ("is_suspended", True, False),
            ("deployer.deployment", None, False),
        ]
        for path, value, expected in cases:
            with self.subTest(path=path or "successful kernel switch", value=value):
                status = changed_status(path, value) if path else STATUS
                self.assertEqual(self.run_check(status=status), expected)

    def test_system_paths(self):
        cases = [
            (f"{NEW}/kernel", LINKS["/run/booted-system/kernel"]),
            ("/run/current-system", "/nix/store/manual-test"),
            ("/nix/var/nix/profiles/system-profiles/comin", OLD),
            ("/run/booted-system", NEW),
            (f"{NEW}/kernel", None),
        ]
        for path, target in cases:
            with self.subTest(path=path, target=target):
                self.assertFalse(self.run_check(links={**LINKS, path: target}))

    def test_boot_deployments(self):
        status = changed_status("deployer.deployment.operation", "boot")
        for current, expected in [(OLD, True), ("/nix/store/manual-test", False)]:
            with self.subTest(current=current):
                links = {**LINKS, "/run/current-system": current}
                self.assertEqual(self.run_check(status=status, links=links), expected)

    def test_agent_transitions(self):
        running = changed_status("deployer.is_deploying", True)
        cases = [
            ("deployment finishes", [running, STATUS], True),
            ("agent restarts", [None, STATUS], True),
            ("agent unavailable", [None], False),
            ("malformed status", ["not a status object"], False),
        ]
        for name, sequence, expected in cases:
            with self.subTest(name=name):
                self.assertEqual(self.run_check(sequence=sequence, wait=2), expected)


if __name__ == "__main__":
    unittest.main()
