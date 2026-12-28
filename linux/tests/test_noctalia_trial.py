"""Static tests for isolated Noctalia v5 preview generation."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[2]

@unittest.skipUnless(shutil.which("magick"), "ImageMagick required by theme resolver")
class NoctaliaTrialTests(unittest.TestCase):
    def test_all_saved_themes_render_without_enabling_other_owners(self):
        for name in ("f40", "iss", "pantheon"):
            with self.subTest(theme=name), tempfile.TemporaryDirectory() as td:
                path = Path(td) / "noctalia"
                cmd = [sys.executable, str(ROOT / "linux/noctalia/render.py"),
                       "--theme", name, "--output", str(path)]
                subprocess.run(cmd, check=True, capture_output=True)
                config = tomllib.loads((path / "config.toml").read_text())
                palette = json.loads((path / "palettes/personal.json").read_text())
                original = json.loads((ROOT / f"linux/appearance/themes/{name}.json").read_text())
                self.assertEqual(palette["dark"]["primary"], original["colors"]["accent"])
                self.assertFalse(config["wallpaper"]["enabled"])
                self.assertFalse(config["lockscreen"]["enabled"])
                self.assertFalse(config["shell"]["polkit_agent"])
                self.assertFalse(config["shell"]["clipboard_enabled"])
                self.assertFalse(config["theme"]["templates"]["enable_builtin_templates"])
                self.assertEqual(config["plugins"]["auto_update"], "none")
                self.assertNotEqual(subprocess.run(cmd, capture_output=True).returncode, 0)

if __name__ == "__main__":
    unittest.main()
