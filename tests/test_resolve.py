import importlib.util
from pathlib import Path
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("resolver", ROOT / "tools/resolve.py")
resolver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(resolver)

class ResolverTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        for folder in ("apps", "hardware", "linux"):
            shutil.copytree(ROOT / folder, self.root / folder)
        shutil.copy(ROOT / "defaults.toml", self.root)
        self.profile = self.root / "hardware/laptop/profile.toml"

    def override(self, roles="", add="[]", exclude="[]"):
        self.profile.write_text(f"[roles]\n{roles}\n[selection]\nadd = {add}\nexclude = {exclude}\n")

    def test_profiles(self):
        desktop = resolver.resolve(self.root, "desktop")
        laptop = resolver.resolve(self.root, "laptop")
        self.assertEqual(len(desktop["selected"]), 10)
        self.assertEqual(desktop["selected"], laptop["selected"])
        self.assertIn("nvidia-utils", desktop["packages"]["native"])
        self.assertNotIn("nvidia-utils", laptop["packages"]["native"])
        self.assertIn("brave-bin", laptop["packages"]["aur"])
        self.assertEqual(len(laptop["packages"]["native"]), len(set(laptop["packages"]["native"])))

    def test_exclusion(self):
        self.override(exclude='["steam", "lutris", "gamemode", "foot"]')
        result = resolver.resolve(self.root, "laptop")
        self.assertNotIn("steam", result["selected"])
        self.assertNotIn("steam", result["packages"]["native"])
        self.assertIn("foot", result["selected"])

    def test_role_override(self):
        self.override(roles='editor = "yazi"')
        result = resolver.resolve(self.root, "laptop")
        self.assertEqual(result["roles"]["editor"], "yazi")
        self.assertNotIn("zed", result["selected"])

    def test_invalid(self):
        for profile in ("missing", "../desktop"):
            with self.assertRaises(ValueError):
                resolver.resolve(self.root, profile)
        self.override(add='["missing"]')
        with self.assertRaises(ValueError):
            resolver.resolve(self.root, "laptop")
        self.override(add='["steam"]', exclude='["steam"]')
        with self.assertRaises(ValueError):
            resolver.resolve(self.root, "laptop")

    def test_monitor_override(self):
        self.assertEqual(resolver.resolve(self.root, "laptop")["monitors"], "linux/hyprland/monitors.lua")
        (self.profile.parent / "monitors.lua").write_text("-- test")
        self.assertEqual(resolver.resolve(self.root, "laptop")["monitors"], "hardware/laptop/monitors.lua")

if __name__ == "__main__":
    unittest.main()
