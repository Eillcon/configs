"""SDDM build and recovery tests: no sudo, no login manager restart."""
import json
from pathlib import Path
import tempfile
import tomllib
import subprocess
import shutil
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
import sys
sys.path.insert(0, str(ROOT / "linux/tools"))
import sddm_theme as theme
import sddm_sync as publisher
import deploy


class SddmThemeTests(unittest.TestCase):
    def test_default_build_matches_lock(self):
        with tempfile.TemporaryDirectory() as home:
            files = theme.build(ROOT, Path(home))
            self.assertEqual(files["wallpaper.webp"], (ROOT / "linux/appearance/wallpapers/f40.webp").read_bytes())
            self.assertEqual(files["IslandBackground.qml"], (ROOT / "linux/quickshell/components/IslandBackground.qml").read_bytes())
            self.assertEqual(files["PasswordBackdrop.qml"], (ROOT / "linux/quickshell/components/PasswordBackdrop.qml").read_bytes())
            self.assertIn(b"QtVersion=6", files["metadata.desktop"])
            self.assertNotIn(b"keyboard.", files["Main.qml"])
            self.assertIn(b"onAccepted: root.login()", files["Main.qml"])
            self.assertIn(b"JSON.parse", files["Appearance.qml"])
            config = publisher.config_content(files)
            self.assertIn("CursorTheme=", config)
            self.assertIn("CursorSize=", config)
            self.assertNotIn(b"/home/", files["Appearance.qml"])
            self.assertEqual(publisher.theme_name(files), publisher.theme_name(dict(reversed(list(files.items())))))
            self.assertNotEqual(publisher.theme_name(files), publisher.theme_name({**files, "Main.qml": b"changed"}))

    def test_committed_selection_not_preview(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            state = home / ".configs-rework-state"
            state.mkdir(mode=0o700)
            (state / "state.json").write_text(json.dumps({"theme": "f40", "palette": "fixed", "wallpaper": "iss"}))
            (state / "appearance-preview.json").write_text("{}")
            files = theme.build(ROOT, home)
            self.assertEqual(files["wallpaper.webp"], (ROOT / "linux/appearance/wallpapers/iss.webp").read_bytes())

    def test_state_symlink_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            (home / ".configs-rework-state").symlink_to(home)
            with self.assertRaisesRegex(ValueError, "Unsafe deployment state"):
                theme.selection(home)

    def test_island_override_precedence(self):
        appearance = theme.resolve_appearance(ROOT)
        base = theme.island_values(appearance)
        self.assertEqual(base["opacity"], appearance["panel"]["opacity"])
        self.assertEqual(base["outline"], 0)
        self.assertEqual(base["corner"], appearance["panel"]["height"] / 2)
        appearance["overrides"]["style"].append("backgroundOpacity")
        self.assertEqual(theme.island_values(appearance)["opacity"], appearance["style"]["backgroundOpacity"])
        appearance["overrides"]["panel"].append("opacity")
        self.assertEqual(theme.island_values(appearance)["opacity"], appearance["panel"]["opacity"])

    def test_password_blur_matches_dock_theme(self):
        appearance = theme.resolve_appearance(ROOT)
        for owner in ("hyprland", "panel", "island"):
            appearance["components"][owner] = {
                "style": {**appearance["style"], "blurEnabled": True},
                "colors": appearance["colors"],
            }
        appearance["components"]["hyprland"]["style"].update(blurSize=14, blurPasses=4)
        resolved = theme.island_values(appearance)
        self.assertTrue(resolved["blurEnabled"])
        self.assertEqual((resolved["blurSize"], resolved["blurPasses"]), (14, 4))
        for owner in ("hyprland", "panel", "island"):
            with self.subTest(owner=owner):
                appearance["components"][owner]["style"]["blurEnabled"] = False
                self.assertFalse(theme.island_values(appearance)["blurEnabled"])
                appearance["components"][owner]["style"]["blurEnabled"] = True

    def test_password_backdrop_shared_deployment(self):
        manifest = tomllib.loads((ROOT / "linux/quickshell/deploy.toml").read_text())
        self.assertEqual(manifest["files"]["components/PasswordBackdrop.qml"],
                         ".config/quickshell/personal/components/PasswordBackdrop.qml")
        for filename in ("linux/sddm/Main.qml", "linux/quickshell/lock-trial/shell.qml"):
            qml = (ROOT / filename).read_text()
            self.assertIn("PasswordBackdrop {", qml)
            self.assertIn("backdrop: wallpaperBackdrop", qml)
            self.assertIn("shown: field.text.length > 0 || root.busy", qml)
            self.assertIn("cursorVisible: activeFocus && text.length > 0", qml)
        shared = (ROOT / "linux/quickshell/components/PasswordBackdrop.qml").read_text()
        self.assertIn("sourceItem: root.backdrop", shared)
        self.assertIn("maskSource: mask", shared)
        self.assertIn("active: root.blurEnabled && root.shown", shared)
        self.assertIn("visible: shown", shared)
        self.assertNotIn("Behavior on opacity", shared)

    def test_unowned_dropin_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            config = Path(tmp) / "test.conf"
            config.write_text("[Theme]\nCurrent=custom\n")
            with patch.object(publisher, "CONFIG", config), patch.object(publisher, "root_owned"):
                with self.assertRaisesRegex(ValueError, "unowned"):
                    publisher.current_config()
                config.write_text(publisher.MARKER + "[Theme]\nCurrent=configs-lock-" + "a"*20 + "\n")
                self.assertEqual(publisher.current_config(), config.read_text())

    def test_higher_priority_selection_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            config = directory / "90-configs-lock.conf"
            (directory / "99-local.conf").write_text("[Theme]\nCurrent=custom\n")
            with patch.object(publisher, "CONFIG_DIR", directory), patch.object(publisher, "CONFIG", config), patch.object(publisher, "root_owned"):
                with self.assertRaisesRegex(ValueError, "overrides"):
                    publisher.check_config_conflicts(legacy=directory / "sddm.conf")

    def test_publish_stages_then_selects_and_preserves_previous(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            themes, configs = directory / "themes", directory / "conf"
            themes.mkdir()
            configs.mkdir()
            config = configs / "90-configs-lock.conf"
            previous = publisher.MARKER + "[Theme]\nCurrent=configs-lock-" + "a"*20 + "\n"
            config.write_text(previous)
            files = {"Main.qml": b"test", "wallpaper.webp": b"image"}
            with patch.object(publisher, "THEMES", themes), patch.object(publisher, "CONFIG_DIR", configs), \
                    patch.object(publisher, "CONFIG", config), patch.object(publisher, "root_owned"), \
                    patch.object(publisher, "check_config_conflicts"):
                real_replace = publisher.os.replace
                def select_after_complete(source, destination):
                    self.assertEqual(destination, config)
                    self.assertTrue((themes / publisher.theme_name(files) / "Main.qml").exists())
                    self.assertEqual(config.read_text(), previous)
                    real_replace(source, destination)
                with patch.object(publisher.os, "replace", side_effect=select_after_complete) as replace:
                    path = publisher.publish(files)
                    self.assertEqual(path, themes / publisher.theme_name(files))
                    self.assertIn(publisher.theme_name(files), config.read_text())
                    self.assertEqual(publisher.publish(files), path)
                    self.assertEqual(replace.call_count, 1)
                self.assertEqual((path / "wallpaper.webp").read_bytes(), b"image")

    def test_request_reconstructs_only_trusted_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            request, files = theme.build_request(ROOT, Path(tmp))
            static = theme.static_files(ROOT)
            self.assertEqual(publisher.files_from_request(request, static, files["wallpaper.webp"]), files)
            for malicious in (
                {**request, "path": "/etc/passwd"},
                {**request, "wallpaper": "../etc/passwd"},
                {**request, "expected": "configs-lock-" + "0"*20},
                {**request, "appearance": {**request["appearance"], "style": {
                    **request["appearance"]["style"], "fontFamily": '"; Qt.quit(); "'}}},
                {**request, "island": {**request["island"], "blurPasses": 1000000}},
            ):
                with self.subTest(malicious=list(malicious)), self.assertRaises(ValueError):
                    publisher.files_from_request(malicious, static, files["wallpaper.webp"])
            with self.assertRaisesRegex(ValueError, "unapproved WebP"):
                publisher.files_from_request(request, static, b"arbitrary bytes")
            with self.assertRaisesRegex(ValueError, "template version"):
                publisher.files_from_request(request, {**static, "Main.qml": b"untrusted"}, files["wallpaper.webp"])

    def test_committed_bytes_not_live_preview_or_edited_source(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            state = home / ".configs-rework-state"
            state.mkdir(mode=0o700)
            appearance = theme.resolve_appearance(ROOT, "iss")
            chosen = (ROOT / "linux/appearance/wallpapers/iss.webp").read_bytes()
            targets = {
                ".config/personal-desktop/appearance/active.json": json.dumps(appearance).encode(),
                ".local/share/wallpapers/iss.webp": chosen,
            }
            for target, content in targets.items():
                path = home / target
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
            (state / "state.json").write_text(json.dumps({"theme": "iss", "hashes": {
                key: deploy.digest(value) for key, value in targets.items()}}))
            (state / "appearance-preview.json").write_text('{"wallpaper":"f40"}')
            with patch.object(theme, "resolve_appearance", side_effect=AssertionError("must not read mutable profile")):
                self.assertEqual(theme.build(ROOT, home)["wallpaper.webp"], chosen)
                (home / ".local/share/wallpapers/iss.webp").write_bytes(b"tampered")
                with self.assertRaisesRegex(ValueError, "Committed appearance file differs"):
                    theme.build(ROOT, home)

    def test_policy_and_noninteractive_noop(self):
        self.assertEqual(theme.policy(1000).splitlines()[-1],
                         f'#1000 ALL=(root) NOPASSWD: NOSETENV: {publisher.HELPER} ""')
        with tempfile.TemporaryDirectory() as tmp, \
                patch.object(theme.shutil, "which", return_value="/usr/bin/sddm-greeter-qt6"), \
                patch.object(theme, "helper_ready", return_value=True), \
                patch.object(publisher, "verify"), patch.object(theme.subprocess, "run") as run:
            theme.sync_committed(ROOT, Path(tmp))
            run.assert_not_called()

    def test_stale_theme_uses_only_fixed_helper(self):
        with tempfile.TemporaryDirectory() as tmp, \
                patch.object(theme.shutil, "which", return_value="/usr/bin/sddm-greeter-qt6"), \
                patch.object(theme, "helper_ready", return_value=True), \
                patch.object(publisher, "verify", side_effect=[ValueError("stale"), None]), \
                patch.object(theme.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"", b"")) as run:
            theme.sync_committed(ROOT, Path(tmp))
            self.assertEqual(run.call_args.args[0], ["sudo", "-n", "--", str(publisher.HELPER)])
            payload = json.loads(run.call_args.kwargs["input"])
            self.assertEqual(set(payload), {"appearance", "island", "wallpaper", "expected"})

    def test_gui_never_provisions_missing_helper(self):
        with tempfile.TemporaryDirectory() as tmp, \
                patch.object(theme.shutil, "which", return_value="/usr/bin/sddm-greeter-qt6"), \
                patch.object(theme, "helper_ready", return_value=False), \
                patch.object(publisher, "verify", side_effect=ValueError("stale")), \
                patch.object(theme, "install_sync") as install, patch.object(theme.subprocess, "run") as run:
            with self.assertRaisesRegex(ValueError, "install-sync"):
                theme.sync_committed(ROOT, Path(tmp))
            install.assert_not_called()
            run.assert_not_called()

    def test_cache_limit_refuses_without_changing_selection(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            themes, configs = directory / "themes", directory / "conf"
            themes.mkdir()
            configs.mkdir()
            config = configs / "90-configs-lock.conf"
            previous = publisher.MARKER + "[Theme]\nCurrent=configs-lock-" + "a"*20 + "\n"
            config.write_text(previous)
            with patch.object(publisher, "THEMES", themes), patch.object(publisher, "CONFIG_DIR", configs), \
                    patch.object(publisher, "CONFIG", config), patch.object(publisher, "root_owned"), \
                    patch.object(publisher, "check_config_conflicts"), patch.object(publisher, "MAX_CACHE", 1):
                with self.assertRaisesRegex(ValueError, "cache full"):
                    publisher.publish({"Main.qml": b"test"})
                self.assertEqual(config.read_text(), previous)
                self.assertEqual(list(themes.iterdir()), [])

    def test_root_path_symlink_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            link = Path(tmp) / "link"
            link.symlink_to("/etc/passwd")
            with self.assertRaisesRegex(ValueError, "Unsafe system path"):
                publisher.root_owned(link)


if __name__ == "__main__":
    unittest.main()
