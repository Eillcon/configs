"""Profile tests: no actual compositor/service or user home mutations."""
import importlib.util
import json
from pathlib import Path
import tempfile
import tomllib
import unittest
from unittest.mock import patch
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/noctalia"))
spec = importlib.util.spec_from_file_location("noctalia_profile", ROOT / "linux/noctalia/personal_profile.py")
profile = importlib.util.module_from_spec(spec)
spec.loader.exec_module(profile)

class ProfileTests(unittest.TestCase):
    def test_distinct_generated_config_and_key(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            files, name, path = profile.generated(root, "iss", "fixed", "Virtual-1")
            cfg = tomllib.loads(files[Path("config/noctalia/config.toml")])
            wm = tomllib.loads(files[Path("wm/umbriel.toml")])
            self.assertEqual(cfg["theme"]["custom_palette"], name)
            self.assertIn("personal_profile.py", wm["keybinds"]["Super+T"]["action"])
            self.assertIn("choose", wm["keybinds"]["Super+T"]["action"])
            self.assertTrue(path.endswith("iss.webp"))
            self.assertNotIn(Path("config/noctalia/umbriel.toml"), files)
            self.assertEqual(wm["output"]["Virtual-1"]["workspaces"], [str(i) for i in range(1,11)])
            f40, other, _ = profile.generated(root, "f40", "fixed", "Virtual-1")
            self.assertNotEqual(name, other)

    @unittest.skipUnless(importlib.util.find_spec("tomlkit"), "tomlkit required")
    def test_selective_override_preservation(self):
        text = """# retain comment
[shell]
font_family = "old"
offline_mode = true
[bar.island]
radius = 99
start = ["clock"]
[[bar.island.capsule_group]]
id = "work"
members = ["clock"]
radius = 99
[theme]
source = "builtin"
[wallpaper.monitors.Virtual-1]
path = "old"
[notification]
history_retention_hours = 9
"""
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            files, _, _ = profile.generated(root, "iss", "fixed", "Virtual-1")
            desired = tomllib.loads(files[Path("config/noctalia/config.toml")])
            out = profile.clear_appearance_overrides(text, desired)
            parsed = tomllib.loads(out)
            self.assertIn("# retain comment", out)
            self.assertTrue(parsed["shell"]["offline_mode"])
            self.assertNotIn("font_family", parsed["shell"])
            self.assertNotIn("radius", parsed["bar"]["island"])
            self.assertEqual(parsed["bar"]["island"]["start"], ["clock"])
            self.assertEqual(parsed["bar"]["island"]["capsule_group"][0]["members"], ["clock"])
            self.assertEqual(parsed["bar"]["island"]["capsule_group"][0]["radius"],
                             desired["bar"]["island"]["capsule_group"][0]["radius"])
            self.assertNotIn("source", parsed["theme"])
            self.assertNotIn("path", parsed["wallpaper"]["monitors"]["Virtual-1"])
            self.assertEqual(parsed["notification"]["history_retention_hours"], 9)

    def test_queue_and_offline_activation(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "profile"
            root.mkdir()
            with patch.object(profile, "validate_candidate"):
                profile.apply_offline(root, {"theme":"f40", "palette":"fixed"}, "Virtual-1")
                # Nonappearance state and data are not touched by switching.
                profile.safe_write(root / "data/noctalia/private", "keep")
                profile.queue(root, "iss", "fixed")
                self.assertEqual(profile.marker(root)["theme"], "f40")
                profile.apply_offline(root, profile.marker(root)["pending"], "Virtual-1")
                self.assertEqual(profile.marker(root)["theme"], "iss")
                self.assertNotIn("pending", profile.marker(root))
                self.assertEqual((root / "data/noctalia/private").read_text(), "keep")

    def test_live_switch_uses_native_ipc(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            with patch.object(profile, "validate_candidate"), patch.object(profile, "run") as run:
                profile.apply_offline(root, {"theme":"f40", "palette":"fixed"}, "Virtual-1")
                profile.live_switch(root, "pantheon", "fixed")
                self.assertEqual(profile.marker(root)["theme"], "pantheon")
                self.assertIn(["umbriel", "msg", "config-reload"], [c.args[0] for c in run.call_args_list])
                self.assertTrue(any(c.args[0][:3] == ["noctalia", "msg", "wallpaper-set"] for c in run.call_args_list))
                profile.safe_write(root / "state/noctalia/settings.toml", "[bar.island]\nradius=99\n")
                with self.assertRaises(ValueError):
                    profile.live_switch(root, "iss", "fixed")
                self.assertEqual(profile.marker(root)["theme"], "pantheon")
