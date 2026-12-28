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

    def test_native_split_bar_and_refresh_preserve_profile(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            with patch.object(profile, "validate_candidate"):
                profile.apply_offline(root, {"theme": "f40", "palette": "fixed"}, "Virtual-1")
            config = root / "config/noctalia/config.toml"
            parsed = tomllib.loads(config.read_text())
            bar = parsed["bar"]["island"]
            self.assertEqual(bar["background_opacity"], 0)
            self.assertFalse(bar["compositor_blur"])
            self.assertEqual((bar["start"], bar["center"], bar["end"]),
                             (["group:work"], ["group:activity"], ["group:status"]))
            groups = {g["id"]: g for g in bar["capsule_group"]}
            self.assertEqual(groups["activity"]["members"], ["privacy", "clock", "media"])
            self.assertIn("tray", groups["work"]["members"])
            self.assertIn("volume", groups["status"]["members"])
            self.assertTrue(parsed["widget"]["media"]["hide_when_idle"])
            originals = {p: (root / p).read_bytes() for p in ("profile.json", "wm/umbriel.toml", "wm/foot.ini")}
            with patch.object(profile, "active_session", return_value=True), \
                 patch.object(profile, "validate_candidate"), patch.object(profile, "run") as run:
                profile.refresh_panel(root)
                run.assert_called_once_with(["noctalia", "msg", "config-reload"])
                for path, data in originals.items():
                    self.assertEqual((root / path).read_bytes(), data)
                profile.safe_write(root / "state/noctalia/settings.toml", '[bar.island]\nstart=["clock"]\n')
                with self.assertRaisesRegex(ValueError, "GUI bar overrides"):
                    profile.refresh_panel(root)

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
            profile.safe_write(root / profile.PICKER_MARKER, profile.PICKER_LAYER_VERSION)
            files, _, _ = profile.generated(root, "iss", "fixed", "Virtual-1")
            self.assertEqual(tomllib.loads(files[Path("wm/umbriel.toml")])["keybinds"]["Super+T"]["action"],
                             profile.PICKER_ACTION)

    def test_transparent_picker_migrates_legacy_and_preserves_other_binds(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            files, _, _ = profile.generated(root, "f40", "fixed", "Virtual-1")
            original = files[Path("wm/umbriel.toml")]
            original = original.replace("action = " + json.dumps(profile.terminal_picker(root)),
                                        "action = " + json.dumps(profile.LEGACY_PICKER_ACTION), 1)
            updated = profile.picker_bindings(original, root)
            old = tomllib.loads(original)["keybinds"]
            new = tomllib.loads(updated)["keybinds"]
            self.assertEqual(new["Super+T"]["action"], profile.PICKER_ACTION)
            for key in old.keys() - {"Super+T"}:
                self.assertEqual(old[key], new[key])
            prefix = f"submap[{profile.PICKER_SUBMAP}],"
            self.assertEqual(new[prefix + "Escape"], {"action": "submap reset", "repeat": False})
            self.assertEqual(new[prefix + "Super+T"]["action"], "submap reset")
            self.assertTrue(new[prefix + "Left"]["repeat"])
            self.assertIn("all left", new[prefix + "Left"]["action"])
            self.assertFalse(new[prefix + "Return"]["repeat"])
            self.assertEqual(profile.picker_bindings(updated, root), updated)
            # Pulling the new source alone must not activate the overlay before installation.
            profile.safe_write(root / profile.PICKER_MARKER, "enabled")
            legacy, _, _ = profile.generated(root, "iss", "fixed", "Virtual-1")
            self.assertEqual(tomllib.loads(legacy[Path("wm/umbriel.toml")])["keybinds"]["Super+T"]["action"],
                             profile.LEGACY_PICKER_ACTION)
            profile.safe_write(root / profile.PICKER_MARKER, profile.PICKER_LAYER_VERSION)
            generated, _, _ = profile.generated(root, "iss", "fixed", "Virtual-1")
            self.assertEqual(tomllib.loads(generated[Path("wm/umbriel.toml")])["keybinds"][prefix + "Escape"],
                             new[prefix + "Escape"])
            manifest = tomllib.loads((ROOT / "linux/noctalia/plugins/theme-picker/plugin.toml").read_text())
            self.assertNotIn("panel", manifest)
            self.assertEqual(manifest["layer"][0]["layer"], "overlay")
            self.assertEqual(manifest["layer"][0]["exclusive_zone"], -1)
            self.assertFalse(manifest["layer"][0]["visible"])
            self.assertEqual(manifest["service"][0]["id"], "controller")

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
            self.assertTrue((manifest.parent / "controller.luau").is_file())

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

    def test_preview_snapshot_cancel_and_stale_requests(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            with patch.object(profile, "validate_candidate"):
                profile.apply_offline(root, {"theme": "f40", "palette": "fixed"}, "Virtual-1")
            canonical = {p: (root / p).read_bytes() for p in ("profile.json", "wm/foot.ini", "wm/umbriel.toml", "config/noctalia/config.toml")}
            _, old_palette, old_wallpaper = profile.generated(root, "f40", "fixed", "Virtual-1")
            with patch.object(profile, "active_session", return_value=True), \
                 patch.object(profile.subprocess, "check_output", side_effect=[f"custom {old_palette}\n", old_wallpaper+"\n"]), \
                 patch.object(profile, "preview_ipc") as ipc, patch.object(profile, "report_foot") as foot:
                token = profile.begin_preview(root)["token"]
                profile.preview_theme(root, token, "iss")
                self.assertTrue(profile.preview_record(root)["changed"])
                self.assertEqual(profile.preview_record(root)["previewed"], "iss")
                _, next_palette, next_wallpaper = profile.generated(root, "iss", "fixed", "Virtual-1")
                self.assertTrue((root / f"config/noctalia/palettes/{next_palette}.json").is_file())
                ipc.assert_any_call("wallpaper-set", "Virtual-1", next_wallpaper)
                ipc.assert_any_call("color-scheme-set", "custom", next_palette)
                self.assertEqual(foot.call_count, 1)
                profile.cancel_preview(root, "wrong-token")
                self.assertIsNotNone(profile.preview_record(root))
                profile.cancel_preview(root, token)
                ipc.assert_any_call("wallpaper-set", "Virtual-1", old_wallpaper)
                ipc.assert_any_call("color-scheme-set", "custom", old_palette)
                foot.assert_called_with(root, quiet=True)
                calls = ipc.call_count
                profile.preview_theme(root, token, "pantheon")
                self.assertEqual(ipc.call_count, calls)
                self.assertIsNone(profile.preview_record(root))
            for path, data in canonical.items():
                self.assertEqual((root / path).read_bytes(), data)

    def test_preview_failure_restores_original(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            with patch.object(profile, "validate_candidate"):
                profile.apply_offline(root, {"theme": "f40", "palette": "fixed"}, "Virtual-1")
            _, palette, wallpaper = profile.generated(root, "f40", "fixed", "Virtual-1")
            with patch.object(profile, "active_session", return_value=True), \
                 patch.object(profile.subprocess, "check_output", side_effect=[f"custom {palette}\n", wallpaper+"\n"]), \
                 patch.object(profile, "preview_ipc", side_effect=[None, ValueError("preview failed"), None, None]) as ipc, \
                 patch.object(profile, "report_foot"):
                token = profile.begin_preview(root)["token"]
                with self.assertRaisesRegex(ValueError, "preview failed"):
                    profile.preview_theme(root, token, "iss")
                ipc.assert_any_call("wallpaper-set", "Virtual-1", wallpaper)
                ipc.assert_any_call("color-scheme-set", "custom", palette)
                self.assertIsNone(profile.preview_record(root))
                self.assertEqual(profile.marker(root)["theme"], "f40")

    @unittest.skipUnless(importlib.util.find_spec("tomlkit"), "tomlkit required")
    def test_preview_offline_recovery_preserves_unrelated_state(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            spec = {"theme": "f40", "palette": "fixed", "connector": "Virtual-1"}
            profile.save_marker(root, spec)
            profile.safe_write(root / profile.PREVIEW_RECORD, json.dumps({
                "token": "test", "profile": spec, "changed": True,
                "original": [{"path": ["theme", "source"], "value": "builtin"},
                             {"path": ["wallpaper", "last", "path"], "value": "/original.webp"}]}))
            profile.safe_write(root / "state/noctalia/settings.toml",
                '[theme]\nsource="custom"\ncustom_palette="preview"\nmode="light"\n'
                '[wallpaper.last]\npath="/preview.webp"\n'
                '[wallpaper.monitors.Virtual-1]\npath="/preview.webp"\n'
                '[notification]\nhistory_retention_hours=9\n')
            profile.recover_preview_offline(root)
            out = tomllib.loads(profile.settings_text(root))
            self.assertEqual(out["theme"], {"source": "builtin", "mode": "light"})
            self.assertEqual(out["wallpaper"]["last"]["path"], "/original.webp")
            self.assertNotIn("path", out["wallpaper"]["monitors"]["Virtual-1"])
            self.assertEqual(out["notification"]["history_retention_hours"], 9)
            self.assertIsNone(profile.preview_record(root))

    def test_preview_commit_does_not_restore_after_success(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            spec = {"theme": "f40", "palette": "fixed", "connector": "Virtual-1"}
            profile.save_marker(root, spec)
            profile.safe_write(root / profile.PREVIEW_RECORD, json.dumps({"profile": spec, "token": "test", "changed": True}))
            with patch.object(profile, "active_session", return_value=True), \
                 patch.object(profile, "live_switch") as switch, patch.object(profile, "cancel_preview") as cancel:
                profile.commit_preview(root, "test", "iss")
                switch.assert_called_once_with(root, "iss", "fixed")
                cancel.assert_not_called()
                self.assertIsNone(profile.preview_record(root))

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
