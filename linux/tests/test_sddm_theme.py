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
            self.assertNotIn(b"/home/", files["Appearance.qml"])
            self.assertEqual(theme.theme_name(files), theme.theme_name(dict(reversed(list(files.items())))))
            self.assertNotEqual(theme.theme_name(files), theme.theme_name({**files, "Main.qml": b"changed"}))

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
            with patch.object(theme, "CONFIG", config), patch.object(theme, "root_owned"):
                with self.assertRaisesRegex(ValueError, "unowned"):
                    theme.current_config()
                config.write_text(theme.MARKER + "[Theme]\nCurrent=configs-lock-" + "a"*20 + "\n")
                self.assertEqual(theme.current_config(), config.read_text())

    def test_higher_priority_selection_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            config = directory / "90-configs-lock.conf"
            (directory / "99-local.conf").write_text("[Theme]\nCurrent=custom\n")
            with patch.object(theme, "CONFIG_DIR", directory), patch.object(theme, "CONFIG", config):
                with self.assertRaisesRegex(ValueError, "overrides"):
                    theme.check_config_conflicts(legacy=directory / "sddm.conf")

    def test_publish_stages_then_selects_and_preserves_previous(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            themes, configs = directory / "themes", directory / "conf"
            themes.mkdir()
            configs.mkdir()
            config = configs / "90-configs-lock.conf"
            previous = theme.MARKER + "[Theme]\nCurrent=configs-lock-" + "a"*20 + "\n"
            config.write_text(previous)
            files = {"Main.qml": b"test", "wallpaper.webp": b"image"}
            def fake_sudo(*args, capture=False):
                command, *parts = map(str, args)
                if command == "install":
                    shutil.copyfile(parts[-2], parts[-1])
                elif command == "mv":
                    if Path(parts[-1]) == config:
                        self.assertTrue((themes / theme.theme_name(files) / "Main.qml").exists())
                    Path(parts[-2]).replace(parts[-1])
                else:
                    return subprocess.run([command, *parts], check=True, text=True,
                                          stdout=subprocess.PIPE if capture else None).stdout
            with patch.object(theme, "THEMES", themes), patch.object(theme, "CONFIG_DIR", configs), \
                    patch.object(theme, "CONFIG", config), patch.object(theme, "root_owned"), \
                    patch.object(theme, "check_config_conflicts"), patch.object(theme, "sudo", side_effect=fake_sudo):
                path = theme.publish(files)
                self.assertEqual(path, themes / theme.theme_name(files))
                self.assertIn(theme.theme_name(files), config.read_text())
                self.assertEqual(theme.publish(files), path)
                self.assertEqual((path / "wallpaper.webp").read_bytes(), b"image")

    def test_root_path_symlink_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            link = Path(tmp) / "link"
            link.symlink_to("/etc/passwd")
            with self.assertRaisesRegex(ValueError, "Unsafe system path"):
                theme.root_owned(link)


if __name__ == "__main__":
    unittest.main()
