"""Regression coverage for the personal desktop integration on CachyOS."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "linux/impasto/home/.config/quickshell/scripts"
sys.path.insert(0, str(SCRIPTS))
sys.path.insert(0, str(ROOT / "linux/tools"))
import personal_profiles
import cachyos_roles
import theme_manager

class PersonalProfiles(unittest.TestCase):
    def test_inheritance_and_reset(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(personal_profiles, "STATE", Path(tmp) / "overrides.json"):
            original = personal_profiles.resolve("f40")
            changes = {"preset:minimal": {"colors": {"accent": "#123456"}},
                       "theme:f40": {"colors": {"accent": None}}}
            preview = personal_profiles.resolve("f40", changes)
            self.assertEqual(preview["colors"]["accent"], "#123456")
            self.assertFalse(personal_profiles.STATE.exists())
            self.assertEqual(personal_profiles.resolve("f40"), original)
            self.assertEqual(personal_profiles.save("f40", changes), preview)
            self.assertEqual(personal_profiles.resolve("f40"), preview)
            self.assertEqual(personal_profiles.resolve("iss")["presetColors"]["accent"], "#123456")

    def test_all_profiles_and_invalid_edits(self):
        for theme in ("f40", "iss", "pantheon"):
            profile = personal_profiles.resolve(theme, {})
            self.assertIn("radius", profile["style"])
            self.assertIn("tooltip", profile["components"])
        for edits in ({"theme:f40": {"style": {"radius": -1}}},
                      {"theme:f40": {"colors": {"bad": None}}},
                      {"preset:missing": {}}):
            with self.assertRaises(ValueError):
                personal_profiles.resolve("f40", edits)

    def test_foot_palette_and_zed(self):
        profile = personal_profiles.resolve("f40", {})
        with tempfile.TemporaryDirectory() as tmp, patch.object(theme_manager, "XDG_CONFIG_HOME", tmp), patch.object(theme_manager.subprocess, "run") as live:
            theme_manager.push_foot_palette(profile["colors"], profile)
            palette = (Path(tmp) / "foot/palette.ini").read_text()
            self.assertIn("background=" + profile["colors"]["background"][1:], palette)
            self.assertIn("240=", palette)
            self.assertIn("font=", (Path(tmp) / "foot/profile.ini").read_text())
            self.assertEqual(json.loads(live.call_args.args[0][-1]), profile)
            theme_manager.push_zed_palette(profile["colors"])
            self.assertTrue(json.loads((Path(tmp) / "zed/themes/personal-desktop.json").read_text()))

class Roles(unittest.TestCase):
    def test_roles_and_native_packages(self):
        argv, packages = cachyos_roles.plan()
        self.assertEqual(argv["terminal"], ["foot"])
        self.assertEqual(argv["file_manager"], ["foot", "yazi"])
        self.assertIn("foot", packages["native"])
        self.assertNotIn("steam", packages["native"])
        self.assertFalse(any(p.startswith("linux-") for p in packages["native"]))
        with tempfile.TemporaryDirectory() as tmp:
            cachyos_roles.render(Path(tmp), argv)
            self.assertEqual(json.loads((Path(tmp) / ".config/quickshell/roles.json").read_text()), argv)
            self.assertIn('file_manager = "foot yazi"', (Path(tmp) / ".config/hypr/modules/programs.lua").read_text())

if __name__ == "__main__":
    unittest.main()
