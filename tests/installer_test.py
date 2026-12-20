"""Run with Python 3.10+ and Windows PowerShell. No real editor or network needed."""
import hashlib
from pathlib import Path
import subprocess
import tempfile
import unittest
from zipfile import ZipFile

SCRIPT = Path(__file__).resolve().parents[1] / "addons" / "godot_update" / "install.ps1"


class Installer(unittest.TestCase):
    def reject(self, member, error, wrong_hash=False, cancel=False, edition="standard"):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "editor.zip"
            log = root / "install.log"
            (root / "project.godot").write_text("config_version=5")
            if cancel:
                (root / "install.log.cancel").touch()
            with ZipFile(archive, "w") as fixture:
                fixture.writestr(member, b"fixture")
            digest = "0"*64 if wrong_hash else hashlib.sha256(archive.read_bytes()).hexdigest()
            result = subprocess.run([
                "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "RemoteSigned",
                "-File", SCRIPT, "-PrepareOnly", "-InstallRoot", root / "install", "-EditorPid", "0",
                "-Log", log, "-Archive", archive, "-Version", "4.8-stable", "-Project", root,
                "-Sha256", digest, "-Edition", edition], capture_output=True, timeout=30)
            self.assertNotEqual(result.returncode, 0)
            status = log.read_text(encoding="utf-8")
            self.assertIn("ERROR", status)
            self.assertIn(error, status)
            self.assertNotIn("READY", status)
            self.assertFalse((root / "install" / "escape").exists())
            self.assertFalse(list((root / "install").glob(".stage-*")))

    def test_hash(self):
        self.reject("readme", "SHA-256", wrong_hash=True)

    def test_traversal(self):
        for name in ("../escape", "/escape", "ok/../../escape", "ok\\..\\escape", "a:stream", "NUL.txt"):
            with self.subTest(name=name):
                self.reject(name, "Chemin")

    def test_cancel(self):
        self.reject("readme", "annul", cancel=True)

    def test_missing_editor(self):
        self.reject("readme", "absent", edition="mono")


if __name__ == "__main__":
    unittest.main(verbosity=2)
