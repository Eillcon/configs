"""Integration tests using real Chezmoi and a disposable home."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from test_resolve import seed_selection

ROOT = Path(__file__).resolve().parent.parent


@unittest.skipUnless(shutil.which("chezmoi"), "Chezmoi is not installed")
@unittest.skipIf(os.geteuid() == 0, "Deployment runs as a normal user")
class DeploymentTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        base = Path(self.tmp.name)
        self.repo = base / "repo"
        self.home = base / "home"
        self.home.mkdir()
        shutil.copytree(ROOT, self.repo, ignore=shutil.ignore_patterns(".git", "__pycache__"))
        seed_selection(self.repo)
        self.env = dict(os.environ, HOME=str(self.home))
        self.env.pop("WAYLAND_DISPLAY", None)
        self.env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
        for key, relative in {
            "XDG_CONFIG_HOME": ".config", "XDG_STATE_HOME": ".local/state",
            "XDG_DATA_HOME": ".local/share", "XDG_CACHE_HOME": ".cache",
        }.items():
            self.env[key] = str(self.home / relative)
        self.config = self.home / ".config/chezmoi/personal-desktop.json"
        self.foot = self.home / ".config/foot/foot.ini"
        self.monitor = self.home / ".config/hypr/monitors.lua"

    def sync(self, *args, expected=0):
        result = subprocess.run(["bash", str(self.repo / "sync.sh"), *args],
                                env=self.env, cwd=self.home,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
        return result

    def test_preview_apply_repeat_and_update(self):
        self.sync(expected=1)
        self.sync("--profile", "vm")
        self.assertFalse(self.config.exists())
        self.assertFalse(self.foot.exists())
        self.sync("--profile", "vm", "--apply")
        self.assertEqual(json.loads(self.config.read_text())["data"]["profile"], "vm")
        canonical = self.repo / "apps/foot/foot.ini"
        self.assertIn("pad=10x10", self.foot.read_text())
        self.assertIn("[colors-dark]", self.foot.read_text())
        self.assertFalse(self.foot.is_symlink())
        self.assertFalse(self.monitor.exists())
        self.sync("--verify")
        self.assertEqual(self.sync().stdout, "")
        before = self.foot.stat().st_mtime_ns
        self.sync("--apply")
        self.assertEqual(self.foot.stat().st_mtime_ns, before)
        canonical.write_text("[main]\npad=12x12\n")
        self.assertIn("pad=12x12", self.sync().stdout)
        self.sync("--apply")
        self.assertIn("pad=12x12", self.foot.read_text())
        self.assertIn("[colors-dark]", self.foot.read_text())
        self.sync("--verify")

    def test_empty_placeholder_preserves_existing(self):
        self.foot.parent.mkdir(parents=True)
        self.foot.write_text("existing user configuration\n")
        (self.repo / "apps/foot/foot.ini").write_text("  \n")
        self.sync("--profile", "vm", "--apply")
        self.assertEqual(self.foot.read_text(), "existing user configuration\n")

    def test_inactive_app_preserves_existing(self):
        self.foot.parent.mkdir(parents=True)
        self.foot.write_text("existing user configuration\n")
        alternative = self.repo / "apps/alternative"
        alternative.mkdir()
        (alternative / "module.toml").write_text(
            '[application]\ncommand = "alternative"\nterminal = false\n'
            '[packages.arch]\nnative = ["alternative"]\naur = []\n')
        profile = self.repo / "hardware/vm/profile.toml"
        profile.write_text('[roles]\nterminal = "alternative"\n'
                           '[selection]\nadd = []\nexclude = ["steam", "lutris", "gamemode"]\n')
        self.sync("--profile", "vm", "--apply")
        self.assertEqual(self.foot.read_text(), "existing user configuration\n")

    def test_monitor_override_and_fallback(self):
        shared = self.repo / "linux/hyprland/monitors.lua"
        override = self.repo / "hardware/vm/monitors.lua"
        shared.write_text("-- shared monitor config\n")
        self.sync("--profile", "vm", "--apply")
        self.assertEqual(self.monitor.read_bytes(), shared.read_bytes())
        override.write_text("-- VM monitor config\n")
        self.sync("--apply")
        self.assertEqual(self.monitor.read_bytes(), override.read_bytes())

    def test_bad_profile_does_not_deploy(self):
        self.sync("--profile", "unknown", "--apply", expected=1)
        self.assertFalse(self.config.exists())
        self.assertFalse(self.foot.exists())


if __name__ == "__main__":
    unittest.main()
