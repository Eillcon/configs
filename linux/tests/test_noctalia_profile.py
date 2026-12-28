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

    def test_graphical_picker_catalog_and_binding(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            profile.save_marker(root, {"theme": "f40", "palette": "fixed", "connector": "Virtual-1",
                                       "pending": {"theme": "iss", "palette": "fixed"}})
            catalog = profile.catalog(root)
            self.assertEqual((catalog["active"], catalog["pending"]), ("f40", "iss"))
            self.assertEqual({theme["id"] for theme in catalog["themes"]}, {"f40", "iss", "pantheon"})
            for theme in catalog["themes"]:
                self.assertTrue(Path(theme["wallpaper"]).is_file())
                self.assertEqual(len(theme["colors"]), 5)
            profile.safe_write(root / profile.PICKER_MARKER, "enabled")
            files, _, _ = profile.generated(root, "iss", "fixed", "Virtual-1")
            self.assertEqual(tomllib.loads(files[Path("wm/umbriel.toml")])["keybinds"]["Super+T"]["action"],
                             profile.PICKER_ACTION)

    def test_picker_install_and_reload_failure_rollback(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            with patch.object(profile, "validate_candidate"):
                profile.apply_offline(root, {"theme": "f40", "palette": "fixed"}, "Virtual-1")
            wm = root / "wm/umbriel.toml"
            original = wm.read_bytes()
            calls = []
            def run(args, env=None):
                calls.append(args)
                if args == ["umbriel", "msg", "config-reload"] and len(calls) == 4:
                    raise ValueError("reload failure")
            with patch.object(profile, "active_session", return_value=True), \
                 patch.object(profile, "check_versions"), patch.object(profile, "run", side_effect=run), \
                 patch.object(profile.subprocess, "check_output", return_value="eillcon/theme-picker [local] 1.0.0 enabled\n"), \
                 patch.object(profile.subprocess, "run"):
                with self.assertRaises(ValueError):
                    profile.install_picker(root)
                self.assertEqual(wm.read_bytes(), original)
                self.assertFalse((root / profile.PICKER_MARKER).exists())
                calls.clear()
                with patch.object(profile, "run"):
                    profile.install_picker(root)
            self.assertEqual(tomllib.loads(wm.read_text())["keybinds"]["Super+T"]["action"], profile.PICKER_ACTION)
            manifest = root / "data/noctalia/plugins/theme-picker/plugin.toml"
            self.assertEqual(tomllib.loads(manifest.read_text())["id"], profile.PICKER_ID)
            self.assertTrue((root / profile.PICKER_MARKER).exists())

    def test_picker_only_queues_for_style_conflict(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            with patch.object(profile, "active_session", return_value=True), \
                 patch.object(profile, "live_switch") as switch, patch.object(profile, "queue") as queue:
                profile.apply_picker(root, "iss")
                switch.assert_called_once_with(root, "iss", "fixed")
                queue.assert_not_called()
                profile.safe_write(root / "state/noctalia/settings.toml", "[bar.island]\nradius = 10\n")
                profile.apply_picker(root, "pantheon")
                queue.assert_called_once_with(root, "pantheon", "fixed")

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
