"""Shared appearance, adapter and deployment regression tests."""
import configparser
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import tomllib
import unittest

from test_deploy import ROOT, DeploymentTests as Fixture

spec = importlib.util.spec_from_file_location("desktop_appearance", ROOT / "linux/appearance/generate.py")
theme = importlib.util.module_from_spec(spec)
spec.loader.exec_module(theme)


class AppearanceTests(unittest.TestCase):
    def test_fixed_palettes_and_adapters(self):
        for name in theme.THEMES:
            with self.subTest(theme=name):
                a = theme.resolve_appearance(ROOT, name)
                self.assertGreaterEqual(theme.contrast(a["colors"]["text"], a["colors"]["background"]), 4.5)
                self.assertGreaterEqual(theme.contrast(a["colors"]["accentText"], a["colors"]["accent"]), 4.5)
                outputs = theme.adapters(ROOT, a, ["foot", "yazi", "zed"])
                ini = configparser.ConfigParser()
                ini.read_string(outputs["foot"])
                self.assertEqual(ini["colors-dark"]["background"], a["colors"]["background"][1:])
                self.assertEqual(ini["colors-dark"]["alpha"], str(a["style"]["backgroundOpacity"]))
                self.assertEqual(tomllib.loads(outputs["yazi"])["mgr"]["cwd"]["fg"], a["colors"]["accent"])
                zed = json.loads(outputs["zed"])
                self.assertEqual(zed["themes"][0]["style"]["text.accent"], a["colors"]["accent"])
                self.assertEqual(theme.adapters(ROOT, a, []), {})

    @unittest.skipUnless(shutil.which("magick"), "ImageMagick not installed")
    def test_wallpaper_extraction(self):
        for name in theme.THEMES:
            a = theme.resolve_appearance(ROOT, name, "wallpaper")
            self.assertEqual(a, theme.resolve_appearance(ROOT, name, "wallpaper"))
            self.assertNotEqual(a["colors"], theme.resolve_appearance(ROOT, name)["colors"])
            for key in ("text", "textMuted", "accent"):
                self.assertGreaterEqual(theme.contrast(a["colors"][key], a["colors"]["surface"]), 4.5)
            self.assertGreaterEqual(theme.contrast(a["colors"]["accentText"], a["colors"]["accent"]), 4.5)

    def test_invalid_appearance(self):
        for name, mode in (("../f40", "fixed"), ("f40", "unknown")):
            with self.assertRaises(ValueError):
                theme.resolve_appearance(ROOT, name, mode)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copytree(ROOT / "linux/appearance", root / "linux/appearance")
            file = root / "linux/appearance/style.json"
            data = json.loads(file.read_text())
            data["backgroundOpacity"] = 2
            file.write_text(json.dumps(data))
            with self.assertRaises(ValueError):
                theme.resolve_appearance(root)


@unittest.skipUnless(shutil.which("chezmoi"), "Chezmoi not installed")
@unittest.skipIf(os.geteuid() == 0, "Deployment runs as a normal user")
class AppearanceDeploymentTests(unittest.TestCase):
    setUp = Fixture.setUp
    sync = Fixture.sync

    def test_wallpaper_assets_and_theme_switch(self):
        self.sync("--profile", "vm", "--apply")
        active = self.home / ".config/personal-desktop/appearance/active.json"
        self.assertEqual(json.loads(active.read_text()), theme.resolve_appearance(self.repo))
        for name in theme.THEMES:
            self.assertEqual((self.home / f".local/share/wallpapers/{name}.webp").read_bytes(),
                             (self.repo / f"linux/appearance/wallpapers/{name}.webp").read_bytes())
        self.assertTrue(os.access(self.home / ".local/bin/personal-wallpaper", os.X_OK))
        before = active.read_bytes()
        self.sync("--theme", "iss", "--dry-run")
        self.assertEqual(active.read_bytes(), before)
        self.assertEqual(json.loads(self.config.read_text())["data"]["theme"], "f40")
        self.sync("--theme", "iss", "--apply")
        a = theme.resolve_appearance(self.repo, "iss")
        self.assertEqual(json.loads(active.read_text()), a)
        self.assertIn("background=" + a["colors"]["background"][1:], self.foot.read_text())
        self.assertIn('accent = "' + a["colors"]["accent"] + '"',
                      (self.home / ".config/hypr/appearance.lua").read_text())
        self.assertEqual(tomllib.loads((self.home / ".config/yazi/theme.toml").read_text())["mgr"]["cwd"]["fg"], a["colors"]["accent"])
        self.assertEqual(json.loads((self.home / ".config/zed/themes/personal-desktop.json").read_text())["themes"][0]["style"]["text.accent"], a["colors"]["accent"])
        self.sync("--verify")
        self.assertEqual(self.sync().stdout, "")
        self.sync("--theme", "pantheon", "--apply")
        self.assertEqual(json.loads(active.read_text())["theme"], "pantheon")
        self.sync("--verify")

    @unittest.skipUnless(shutil.which("magick"), "ImageMagick not installed")
    def test_persist_wallpaper_mode(self):
        self.sync("--profile", "vm", "--palette", "wallpaper", "--apply")
        self.assertEqual(json.loads(self.config.read_text())["data"]["palette"], "wallpaper")
        self.sync("--theme", "iss", "--apply")
        active = json.loads((self.home / ".config/personal-desktop/appearance/active.json").read_text())
        self.assertEqual(active, theme.resolve_appearance(self.repo, "iss", "wallpaper"))
        self.sync("--verify")
        self.assertEqual(self.sync().stdout, "")

    def test_live_refresh_commands(self):
        bin_dir = self.home / "bin"
        bin_dir.mkdir()
        log = self.home / "refresh.log"
        for command in ("hyprctl", "awww"):
            path = bin_dir / command
            path.write_text('#!/bin/sh\nprintf "%s %s\\n" "$(basename "$0")" "$*" >> "$REFRESH_LOG"\n')
            path.chmod(0o755)
        self.env.update(PATH=str(bin_dir) + os.pathsep + self.env["PATH"],
                        WAYLAND_DISPLAY="wayland-test", HYPRLAND_INSTANCE_SIGNATURE="test", REFRESH_LOG=str(log))
        self.sync("--profile", "vm", "--apply")
        content = log.read_text()
        self.assertIn("hyprctl reload", content)
        self.assertIn("hyprctl configerrors", content)
        self.assertIn("awww img --transition-type none " + str(self.home / ".local/share/wallpapers/f40.webp"), content)

    def test_inactive_adapters(self):
        profile = self.repo / "hardware/vm/profile.toml"
        profile.write_text('[roles]\neditor = "brave"\nfile_manager = "brave"\n'
                           '[selection]\nadd = []\nexclude = ["steam", "lutris", "gamemode"]\n')
        self.sync("--profile", "vm", "--apply")
        self.assertFalse((self.home / ".config/yazi/theme.toml").exists())
        self.assertFalse((self.home / ".config/zed/themes/personal-desktop.json").exists())

del Fixture
