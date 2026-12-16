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
        data = m.load(m.ROOT / "defaults.toml")
        expected = {value for value in roles.values() if value} | set(data["selection"]["additional"])
        self.assertEqual(set(mods), expected)
    def test_packages(self):
        native, aur = m.packages()
        self.assertIn("noctalia", native)
        self.assertIn("mangowm", native)
        _, mods = m.selected()
        if "brave" in mods:
            self.assertIn("brave-bin", aur)
        self.assertNotIn("quickshell", native)
        if "nvim" not in mods:
            self.assertNotIn("neovim", native)
    def test_render(self):
        files = m.desired()
        config = files[m.CFG / "noctalia/config.toml"]
        self.assertNotIn(b"@CONFIG@", config)
        self.assertEqual(m.tomllib.loads(config.decode())["dock"]["enabled"], False)
        self.assertEqual(m.tomllib.loads(config.decode())["idle"]["behavior"]["lock"]["timeout"], 600)
    def test_app_deployment(self):
        _, mods = m.selected()
        files = m.desired()
        for mod in mods.values():
            for entry in mod.get("deploy", []):
                base = m.CFG if entry["base"] == "config" else m.HOME
                self.assertIn(base / entry["target"], files)
    def test_mango_current_keys(self):
        text = (m.ROOT / "linux/compositors/mango/config.conf").read_text()
        keys = {line.split("=", 1)[0] for line in text.splitlines() if "=" in line}
        self.assertTrue({"gap_inner_horizontal", "gap_inner_vertical", "gap_outer_horizontal", "gap_outer_vertical", "border_px"} <= keys)
        self.assertFalse({"gappih", "gappiv", "gappoh", "gappov", "borderpx"} & keys)
    def test_pinned_plugins(self):
        native, _ = m.packages()
        self.assertIn("gcc", native)
        config = m.tomllib.loads(m.desired()[m.CFG / "noctalia/config.toml"].decode())
        self.assertIn("alexander/game-launcher", config["plugins"]["enabled"])
        self.assertIn("noctalia/notes", config["plugins"]["enabled"])
        self.assertNotIn("omerfuyar/plugin-hub", config["plugins"]["enabled"])
        self.assertEqual(config["plugins"]["auto_update"], "none")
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
