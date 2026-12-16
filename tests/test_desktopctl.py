import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch
import tempfile

spec = importlib.util.spec_from_file_location("desktopctl", Path(__file__).resolve().parents[1] / "tools/desktopctl.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class DesktopTests(unittest.TestCase):
    def test_roles(self):
        roles, mods = m.selected()
        self.assertEqual(roles["editor"], "zed")
        self.assertNotIn("nvim", mods)
        self.assertNotIn("vicinae", mods)
    def test_packages(self):
        native, aur = m.packages()
        self.assertIn("noctalia", native)
        self.assertIn("mangowm", native)
        self.assertIn("brave-bin", aur)
        self.assertNotIn("quickshell", native)
        self.assertNotIn("neovim", native)
    def test_render(self):
        files = m.desired()
        config = files[m.CFG / "noctalia/config.toml"]
        self.assertNotIn(b"@CONFIG@", config)
        self.assertEqual(m.tomllib.loads(config.decode())["dock"]["enabled"], False)
        self.assertEqual(m.tomllib.loads(config.decode())["idle"]["behavior"]["lock"]["timeout"], 600)
    def test_conflict(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            target = home / "file"
            target.write_bytes(b"local")
            with patch.object(m, "HOME", home), patch.object(m, "LEDGER", home / "ledger"):
                with self.assertRaises(RuntimeError):
                    m.preflight({target: b"new"})
    def test_symlink(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            target = home / "link"
            target.symlink_to(home / "absent")
            with patch.object(m, "HOME", home):
                with self.assertRaises(RuntimeError):
                    m.checked(target)

if __name__ == "__main__":
    unittest.main()
