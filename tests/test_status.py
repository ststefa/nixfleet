import copy
import importlib.util
import json
import subprocess
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("fleet_status", Path(__file__).resolve().parents[1] / "scripts/status.py")
fleet_status = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fleet_status)


class StatusTests(unittest.TestCase):
    def setUp(self):
        self.generation = {
            "uuid": "generation", "source": {"git": {"selected_commit_id": "target"}},
            "eval_status": "evaluated", "build_status": "built", "out_path": "/nix/store/new",
        }
        self.status = {
            "builder": {"generation": self.generation},
            "deployer": {"deployment": {
                "generation": copy.deepcopy(self.generation), "status": "done", "operation": "switch",
            }},
        }

    def state(self, running="/nix/store/new"):
        return fleet_status.classify(self.status, running, "target")[0]

    def test_success_requires_running_output(self):
        self.assertEqual(self.state(), "applied")
        self.assertEqual(self.state("/nix/store/old"), "waiting for deployment")

    def test_noop_does_not_require_new_deployment_record(self):
        self.status["deployer"]["deployment"]["generation"]["source"]["git"]["selected_commit_id"] = "older"
        self.assertEqual(self.state(), "already current")

    def test_failures_and_active_builds(self):
        for field, value, expected in [
            ("eval_err", "evaluation failed", "evaluation failed"),
            ("build_err", "build failed", "build failed"),
        ]:
            with self.subTest(field=field):
                self.generation[field] = value
                self.assertEqual(self.state(), expected)
                del self.generation[field]
        self.status["builder"]["is_building"] = True
        self.assertEqual(self.state("/nix/store/old"), "building")
        self.status["builder"]["is_building"] = False
        self.status["deployer"]["deployment"].update(status="error", error_msg="switch failed")
        self.assertEqual(self.state(), "deployment failed")

    def test_boot_and_test_are_distinguished(self):
        self.status["deployer"]["deployment"]["operation"] = "boot"
        self.assertEqual(self.state("/nix/store/old"), "reboot pending")
        self.status["deployer"]["deployment"]["operation"] = "test"
        self.assertEqual(self.state(), "applied (test)")

    def test_confirmation_and_missing_commit(self):
        self.status["deploy_confirmer"] = {"submitted": "generation", "confirmed": ""}
        self.assertEqual(self.state("/nix/store/old"), "awaiting confirmation")
        self.assertEqual(fleet_status.classify({}, "/nix/store/old", "target")[0], "waiting for commit")

    def test_uptime_in_status_row(self):
        self.status["need_to_reboot"] = False
        for seconds, expected in [("9", "00:00:09"), ("90061", "1d 01:01:01"), ("", "?")]:
            with self.subTest(seconds=seconds), patch.object(fleet_status, "run") as run:
                run.return_value.stdout = json.dumps(self.status) + "\n/nix/store/new\n" + seconds + "\n"
                row, _ = fleet_status.inspect("host", "target")
                self.assertEqual(row, ("host", "target", "applied", "no", expected))
                run.assert_called_once()

    def test_offline_host_does_not_abort_overview(self):
        with patch.object(fleet_status, "run", side_effect=subprocess.TimeoutExpired("ssh", 30)):
            row, _ = fleet_status.inspect("offline", "target")
        self.assertEqual(row[2:], ("unreachable", "?", "?"))


if __name__ == "__main__":
    unittest.main()
