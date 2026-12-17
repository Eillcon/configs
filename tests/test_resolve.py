import importlib.util
from pathlib import Path
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("resolver", ROOT / "tools/resolve.py")
resolver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(resolver)

def seed_selection(root):
    """Stable test manifests so changing real device selections is supported."""
    roles = ('[roles]\nbrowser = "brave"\neditor = "zed"\nterminal = "foot"\n'
             'shell = "zsh"\nfile_manager = "yazi"\n')
    (root / "defaults.toml").write_text(
        roles + '[selection]\nadditional = ["starship", "steam", "lutris", "gamemode", "mise"]\n')
    for profile in ("desktop", "laptop", "vm"):
        folder = root / "hardware" / profile
        folder.mkdir(parents=True, exist_ok=True)
        exclude = '["steam", "lutris", "gamemode"]' if profile == "vm" else "[]"
        (folder / "profile.toml").write_text(
            f"[roles]\n[selection]\nadd = []\nexclude = {exclude}\n")
        (folder / "packages.txt").write_text(
            "nvidia-utils\nlib32-nvidia-utils\n" if profile == "desktop" else "")
        (folder / "monitors.lua").write_text("")
    (root / "linux/hyprland/monitors.lua").write_text("")


class ResolverTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        for folder in ("apps", "hardware", "linux"):
            shutil.copytree(ROOT / folder, self.root / folder)
        shutil.copy(ROOT / "defaults.toml", self.root)
        seed_selection(self.root)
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

    def test_vm_profile(self):
        plan = resolver.resolve(self.root, "vm")
        self.assertEqual(set(plan["selected"]),
                         set(resolver.resolve(self.root, "desktop")["selected"])
                         - {"steam", "lutris", "gamemode"})
        self.assertNotIn("nvidia-utils", plan["packages"]["native"])
        self.assertNotIn("steam", plan["packages"]["native"])
        self.assertFalse(any(p.startswith("lib32-") for p in plan["packages"]["native"]))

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
