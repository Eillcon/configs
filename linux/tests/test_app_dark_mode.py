"""Native application appearance configuration without a desktop session."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location(
    "app_dark_mode", ROOT / "linux/appearance/app-dark-mode.py")
dark = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dark)


class AppDarkModeTests(unittest.TestCase):
    def test_default_preserves_other_settings_and_is_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            qt = home / ".config/qt6ct/qt6ct.conf"
            qt.parent.mkdir(parents=True)
            qt.write_text("[Appearance]\n# keep comment\nstyle=Breeze\nicon_theme=WhiteSur\n"
                          "[Fonts]\ngeneral=existing\n")
            gtk = home / ".config/gtk-3.0/settings.ini"
            gtk.parent.mkdir()
            gtk.write_text("[Settings]\ngtk-cursor-theme-name=Bibata\n")
            with patch.object(dark.subprocess, "run") as run:
                run.return_value = subprocess.CompletedProcess([], 0, "'default'\n", "")
                dark.apply(home)
                calls = [call.args[0] for call in run.call_args_list]
                self.assertIn(["gsettings", "set", "org.gnome.desktop.interface",
                               "color-scheme", "prefer-dark"], calls)
                self.assertIn(["gsettings", "set", "org.gnome.desktop.interface",
                               "gtk-theme", "Adwaita-dark"], calls)
                self.assertIn("gtk-theme-name=Adwaita-dark", gtk.read_text())
                self.assertIn("gtk-cursor-theme-name=Bibata", gtk.read_text())
                self.assertIn("gtk-application-prefer-dark-theme=1",
                              (home / ".config/gtk-4.0/settings.ini").read_text())
                self.assertIn("style=Fusion", qt.read_text())
                self.assertIn("custom_palette=true", qt.read_text())
                self.assertIn("color_scheme_path=/usr/share/qt6ct/colors/darker.conf", qt.read_text())
                self.assertIn("# keep comment\n", qt.read_text())
                self.assertIn("icon_theme=WhiteSur", qt.read_text())
                self.assertIn("[Fonts]\ngeneral=existing", qt.read_text())
                previous = qt.stat().st_mtime_ns
                run.reset_mock()
                run.side_effect = [
                    subprocess.CompletedProcess([], 0, "'prefer-dark'\n", ""),
                    subprocess.CompletedProcess([], 0, "'Adwaita-dark'\n", ""),
                ]
                dark.apply(home)
                self.assertEqual(qt.stat().st_mtime_ns, previous)
                self.assertEqual(run.call_count, 2)

    def test_symlink_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            target = home / "other"
            target.mkdir()
            (home / ".config").symlink_to(target, target_is_directory=True)
            with self.assertRaisesRegex(ValueError, "symlink"):
                dark.set_ini(home, ".config/gtk-3.0/settings.ini", "Settings", {"key": "value"})
            self.assertFalse((target / "gtk-3.0").exists())
