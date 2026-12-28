"""Offline tests for opt-in greeter configuration; no root/PAM mutations."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/noctalia"))
from greeter import merge_greetd, render, SESSION
from generate import resolve_appearance

ORIGINAL = """# example
[terminal]
vt = 1

[default_session]
command = "agreety --cmd $SHELL"
user = "greeter"
"""

class GreeterTests(unittest.TestCase):
    def test_merge_preserves_other_settings(self):
        result = merge_greetd(ORIGINAL)
        expected = tomllib.loads(ORIGINAL)
        expected["default_session"]["command"] = "/usr/bin/noctalia-greeter-session"
        self.assertEqual(tomllib.loads(result), expected)
        self.assertTrue(result.startswith("# example"))
        self.assertEqual(merge_greetd(result), result)

    def test_refuse_existing_login(self):
        for value in (
            ORIGINAL.replace("agreety --cmd $SHELL", "custom"),
            ORIGINAL.replace('"greeter"', '"otheruser"'),
            ORIGINAL + '\n[initial_session]\ncommand = "shell"\nuser = "user"\n',
        ):
            with self.subTest(value=value), self.assertRaises(ValueError):
                merge_greetd(value)

    @unittest.skipUnless(shutil.which("magick"), "ImageMagick required")
    def test_themes_and_session_entry(self):
        for theme in ("f40", "iss", "pantheon"):
            with self.subTest(theme=theme), tempfile.TemporaryDirectory() as td:
                tmp = Path(td)
                config = tmp / "greetd.toml"
                config.write_text(ORIGINAL)
                output = tmp / "out"
                subprocess.run([sys.executable, str(ROOT / "linux/noctalia/greeter.py"),
                                "--theme", theme, "--greetd", str(config),
                                "--output", str(output)], check=True)
                profile = resolve_appearance(ROOT, theme)
                cfg = tomllib.loads((output / "greeter.toml").read_text())
                self.assertEqual(cfg["session"]["default"], SESSION)
                self.assertEqual(cfg["keyboard"]["layout"], "gb")
                self.assertEqual(cfg["appearance"]["palette"]["primary"], profile["colors"]["accent"])
                self.assertEqual(len(cfg["appearance"]["palette"]), 16)
                self.assertEqual(cfg["appearance"]["wallpaper"]["path"], "/var/lib/noctalia-greeter/personal-wallpaper.webp")
                self.assertEqual((output / "wallpaper.webp").read_bytes(),
                    (ROOT / "linux/appearance/wallpapers" / (profile["wallpaperId"] + ".webp")).read_bytes())
                self.assertIn("Exec=/usr/local/bin/configs-noctalia-session " + theme,
                              (output / "session.desktop").read_text())

    def test_package_selection_is_optional(self):
        trial = tomllib.loads((ROOT / "linux/packages.toml").read_text())["arch"]["trials"]
        self.assertEqual(trial["noctalia_greeter"]["native"], ["greetd", "noctalia-greeter"])
        self.assertNotIn("greetd", trial["noctalia"]["native"])
        self.assertFalse(trial["noctalia_greeter"]["aur"])
