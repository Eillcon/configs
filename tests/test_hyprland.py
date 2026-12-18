"""Stage 5 deployment and Lua syntax checks."""
import shutil
import subprocess
import unittest
from test_deploy import ROOT, DeploymentTests as BaseDeploymentTests

class HyprlandTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("luac"), "Lua compiler not installed")
    def test_lua_syntax(self):
        for path in (ROOT / "linux/hyprland").glob("*.lua"):
            subprocess.run(["luac", "-p", str(path)], check=True)

class HyprlandDeploymentTests(BaseDeploymentTests):
    def test_hyprland_targets(self):
        shared = self.repo / "linux/hyprland/monitors.lua"
        shared.write_bytes((ROOT / "linux/hyprland/monitors.lua").read_bytes())
        self.sync("--profile", "vm", "--apply")
        target = self.home / ".config/hypr"
        for source in (self.repo / "linux/hyprland").glob("*.lua"):
            self.assertEqual((target / source.name).read_bytes(), source.read_bytes())
        apps = (target / "selected_apps.lua").read_text()
        self.assertIn('terminal = { command = "foot", terminal = false }', apps)
        self.assertIn('file_manager = { command = "yazi", terminal = true }', apps)
        self.sync("--verify")

    def test_empty_monitor_does_not_skip_compositor(self):
        self.sync("--profile", "vm", "--apply")
        self.assertTrue((self.home / ".config/hypr/hyprland.lua").is_file())
        self.assertFalse(self.monitor.exists())

del BaseDeploymentTests
