import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "modules/services/secrets-activation-log.sh"


class SecretLoggingTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        directory = Path(self.temporary.name)
        self.capture = directory / "journal.jsonl"
        self.logger = directory / "logger"
        self.logger.write_text(
            f"#!{sys.executable}\n"
            "import json, os, sys\n"
            "with open(os.environ['JOURNAL_CAPTURE'], 'a') as target:\n"
            "    target.write(json.dumps({'args': sys.argv[1:], 'entry': sys.stdin.read()}) + '\\n')\n"
            "sys.exit(int(os.environ.get('LOGGER_STATUS', '0')))\n"
        )
        self.logger.chmod(0o700)

    def run_preparation(self, command, logger_status=0):
        result = subprocess.run(
            ["bash", str(SCRIPT), str(self.logger), "bash", "-c", command],
            env={**os.environ, "JOURNAL_CAPTURE": str(self.capture), "LOGGER_STATUS": str(logger_status)},
            capture_output=True, text=True,
        )
        entries = [json.loads(line) for line in self.capture.read_text().splitlines()]
        fields = []
        for entry in entries:
            self.assertEqual(entry["args"], ["--journald"])
            fields.append(dict(line.split("=", 1) for line in entry["entry"].splitlines()))
        return result, fields

    def test_copies_stdout_stderr_and_unterminated_lines_to_unit_journal(self):
        result, entries = self.run_preparation("printf 'first\\n'; printf 'error\\n' >&2; printf 'last'")
        self.assertEqual(result.returncode, 0)
        for entry in entries:
            self.assertEqual(entry["UNIT"], "nixfleet-secrets.service")
            self.assertEqual(entry["SYSLOG_IDENTIFIER"], "nixfleet-secrets")
            self.assertIn(entry["MESSAGE"], result.stdout)
        self.assertEqual([e["MESSAGE"] for e in entries[1:-1]], ["first", "error", "last"])

    def test_preserves_preparation_failure(self):
        result, entries = self.run_preparation("printf 'failed step\\n' >&2; exit 19")
        self.assertEqual(result.returncode, 19)
        self.assertEqual(entries[-1]["PRIORITY"], "3")
        self.assertIn("exit 19", entries[-1]["MESSAGE"])

    def test_unavailable_journal_does_not_fail_successful_preparation(self):
        result, _ = self.run_preparation("printf 'prepared\\n'", logger_status=23)
        self.assertEqual(result.returncode, 0)
        self.assertIn("prepared", result.stdout)
        self.assertIn("journal forwarding failed", result.stderr)

    def test_journal_failure_does_not_hide_preparation_failure(self):
        result, _ = self.run_preparation("exit 17", logger_status=23)
        self.assertEqual(result.returncode, 17)


if __name__ == "__main__":
    unittest.main()
