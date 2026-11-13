import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "modules/services/secrets-link.sh"


class SecretLinkTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.source = self.root / "secrets/huuskontor"
        self.source.parent.mkdir()
        self.destination = self.root / "etc/wireless-secrets.conf"
        self.destination.parent.mkdir()

    def prepare(self, owner=None, check=True):
        return subprocess.run(
            ["bash", str(SCRIPT), str(self.source), str(self.destination),
             str(os.getuid()) if owner is None else owner, str(os.getgid()), "0600"],
            check=check, capture_output=True, text=True,
        )

    def test_imports_existing_file_without_a_server(self):
        contents = b"psk=existing-password\n"
        self.destination.write_bytes(contents)
        self.destination.chmod(0o644)
        self.prepare()
        self.assertTrue(self.destination.is_symlink())
        self.assertEqual(self.destination.readlink(), self.source)
        self.assertEqual(self.source.read_bytes(), contents)
        self.assertEqual(self.source.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.destination.read_bytes(), contents)

    def test_repeated_activation_preserves_the_managed_value(self):
        self.source.write_bytes(b"current-secret")
        self.destination.write_bytes(b"obsolete-secret")
        self.prepare()
        inode = self.destination.lstat().st_ino
        self.prepare()
        self.assertEqual(self.destination.lstat().st_ino, inode)
        self.assertEqual(self.destination.read_bytes(), b"current-secret")

    def test_first_fetch_can_populate_a_dangling_link(self):
        self.prepare()
        self.assertTrue(self.destination.is_symlink())
        self.assertFalse(self.source.exists())
        self.source.write_bytes(b"first-successful-fetch")
        self.assertEqual(self.destination.read_bytes(), b"first-successful-fetch")

    def test_imports_an_existing_external_symlink(self):
        original = self.root / "original-secret"
        original.write_bytes(b"existing-value")
        self.destination.symlink_to(original)
        self.prepare()
        self.assertEqual(self.destination.readlink(), self.source)
        self.assertEqual(self.destination.read_bytes(), b"existing-value")
        self.assertEqual(original.read_bytes(), b"existing-value")

    def test_failed_import_preserves_original_and_cleans_staging(self):
        self.destination.write_bytes(b"keep-this-value")
        result = self.prepare(owner="nixfleet-nonexistent-test-user", check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.destination.is_symlink())
        self.assertEqual(self.destination.read_bytes(), b"keep-this-value")
        self.assertFalse(self.source.exists())
        self.assertEqual(list(self.source.parent.iterdir()), [])

    def test_refuses_storage_symlinks(self):
        original = self.root / "other-file"
        original.write_bytes(b"untouched")
        self.source.symlink_to(original)
        self.assertNotEqual(self.prepare(check=False).returncode, 0)
        self.assertEqual(original.read_bytes(), b"untouched")
        self.assertFalse(self.destination.exists())

    def test_refuses_directory_destinations(self):
        self.destination.mkdir()
        self.assertNotEqual(self.prepare(check=False).returncode, 0)
        self.assertTrue(self.destination.is_dir())


if __name__ == "__main__":
    unittest.main()
