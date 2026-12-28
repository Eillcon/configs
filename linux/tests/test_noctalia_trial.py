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

    def test_fresh_preview_owns_wallpaper_without_installing_old_shell(self):
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "noctalia"
            subprocess.run([sys.executable, str(ROOT / "linux/noctalia/render.py"),
                            "--fresh", "--theme", "iss", "--output", str(out)],
                           check=True, capture_output=True)
            config = tomllib.loads((out / "config.toml").read_text())
            self.assertTrue(config["wallpaper"]["enabled"])
            self.assertTrue(Path(config["wallpaper"]["default"]["path"]).is_file())
            self.assertTrue(config["wallpaper"]["default"]["path"].endswith("iss.webp"))
            lua = (out / "hyprland.lua").read_text()
            self.assertIn('hl.exec_cmd("noctalia")', lua)
            self.assertIn('hl.bind("SUPER + SHIFT + E", hl.dsp.exit())', lua)
            self.assertNotIn("quickshell", lua)
            packages = tomllib.loads((ROOT / "linux/packages.toml").read_text())
            trial = packages["arch"]["trials"]["noctalia"]
            self.assertIn("noctalia", trial["native"])
            self.assertNotIn("quickshell", trial["native"])
            self.assertFalse(trial["aur"])

if __name__ == "__main__":
    unittest.main()
