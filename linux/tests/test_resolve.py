import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("resolver", ROOT / "linux/tools/resolve.py")
resolver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(resolver)


class ResolverTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for directory in ("apps", "hardware", "linux"):
            shutil.copytree(ROOT / directory, self.root / directory)
        self.profile = self.root / "hardware/laptop/profile.toml"
        selections = self.root / "linux/selections.toml"
        selections.write_text(selections.read_text().replace(
            'kernels = ["linux-cachyos", "linux-cachyos-lts"]', "kernels = []"))
        self.manifest = self.root / "linux/packages.toml"

    def resolve(self, profile="laptop"):
        return resolver.resolve(self.root, profile)

    def override(self, roles="", add="[]", exclude="[]"):
        self.profile.write_text(f"[roles]\n{roles}\n[selection]\nadd = {add}\nexclude = {exclude}\n")

    def test_actual_historical_profile_packages(self):
        for profile, count in (("desktop", 84), ("laptop", 84), ("vm", 83)):
            with self.subTest(profile=profile):
                p = self.resolve(profile)
                self.assertEqual(len(p["packages"]["native"]), count)
                self.assertEqual(p["packages"]["aur"], [
                    "bibata-cursor-theme-bin", "brave-bin", "whitesur-icon-theme"])
                self.assertFalse(p["install_ready"])
                self.assertEqual(p["system"]["kernels"], [])

    def test_actual_historical_package_sets(self):
        expected = json.loads((ROOT / "linux/tests/historical-packages.json").read_text())
        for profile, plan in expected.items():
            with self.subTest(profile=profile):
                actual = self.resolve(profile)
                # Historical baseline plus explicit desktop/session/boot dependencies.
                packages = dict(plan["packages"])
                packages["native"] = sorted(set(packages["native"]) | {"chezmoi", "rtkit", "glib2", "gsettings-desktop-schemas", "hypridle", "hyprlock", "less",
                                                                       "plymouth", "uwsm", "limine", "efibootmgr", "btrfs-progs", "binutils"}
                                             | ({"xorg-xrandr"} if profile == "vm" else set()))
                if profile == "desktop":
                    # NVIDIA packages now depend on detected hardware, not the chassis profile.
                    packages["native"] = sorted(set(packages["native"]) - {"nvidia-utils", "lib32-nvidia-utils"})
                self.assertEqual(actual["packages"], packages)
                for field in ("roles", "selected"):
                    self.assertEqual(actual[field], plan[field])

    def test_vm_excludes_gaming(self):
        plan = self.resolve("vm")
        self.assertEqual(set(self.resolve("desktop")["selected"]) - set(plan["selected"]),
                         {"steam", "lutris", "gamemode"})
        self.assertFalse(any(p.startswith("lib32-") for p in plan["packages"]["native"]))

    def test_launch_argv(self):
        argv = self.resolve()["launch_argv"]
        self.assertEqual(argv["terminal"], ["foot"])
        self.assertEqual(argv["file_manager"], ["foot", "yazi"])
        self.assertEqual(argv["editor"], ["zed"])
        self.assertEqual(argv["shell"], ["zsh"])

    def test_invalid_role(self):
        for role, module in (("terminal", "yazi"), ("editor", "yazi"), ("shell", "foot")):
            with self.subTest(role=role):
                self.override(roles=f'{role} = "{module}"')
                with self.assertRaisesRegex(ValueError, "incompatible"):
                    self.resolve()

    def test_compatible_new_terminal_and_prefix(self):
        module = self.root / "apps/otherterm"
        module.mkdir()
        (module / "module.toml").write_text(
            '[application]\ncommand = "otherterm"\nterminal = false\nroles = ["terminal"]\nterminal_prefix = ["-e"]\n')
        with self.manifest.open("a") as f:
            f.write('\n[arch.modules.otherterm]\nnative = ["otherterm"]\naur = []\n')
        self.override(roles='terminal = "otherterm"')
        p = self.resolve()
        self.assertEqual(p["launch_argv"]["file_manager"], ["otherterm", "-e", "yazi"])
        self.assertNotIn("foot", p["selected"])
        self.assertNotIn("foot", p["packages"]["native"])

    def test_missing_terminal_prefix(self):
        p = self.root / "apps/foot/module.toml"
        p.write_text(p.read_text().replace("terminal_prefix = []\n", ""))
        with self.assertRaisesRegex(ValueError, "missing launch prefix"):
            self.resolve()

    def test_exclusion(self):
        self.override(exclude='["steam", "lutris", "gamemode"]')
        self.assertNotIn("steam", self.resolve()["packages"]["native"])

    def test_reject_excluded_active_role(self):
        self.override(exclude='["foot"]')
        with self.assertRaisesRegex(ValueError, "Cannot exclude"):
            self.resolve()

    def test_invalid_profile(self):
        for profile in ("missing", "../desktop"):
            with self.assertRaises(ValueError):
                self.resolve(profile)

    def test_unknown_module(self):
        self.override(add='["unknown"]')
        with self.assertRaisesRegex(ValueError, "Unknown modules"):
            self.resolve()

    def test_add_exclude_conflict(self):
        self.override(add='["steam"]', exclude='["steam"]')
        with self.assertRaisesRegex(ValueError, "same application"):
            self.resolve()

    def test_monitor_override(self):
        self.assertEqual(self.resolve()["monitors"], "linux/hyprland/monitors.lua")
        p = self.profile.parent / "monitors.lua"
        p.write_text('hl.monitor({output = ""})\n')
        self.assertEqual(self.resolve()["monitors"], "hardware/laptop/monitors.lua")
        p.write_text(" \n")
        self.assertEqual(self.resolve()["monitors"], "linux/hyprland/monitors.lua")

    def test_missing_or_empty_monitor_fails(self):
        p = self.root / "linux/hyprland/monitors.lua"
        for operation in (lambda: p.write_text(""), p.unlink):
            operation()
            with self.assertRaisesRegex(ValueError, "Missing or empty"):
                self.resolve()

    def test_missing_central_mapping(self):
        s = self.manifest.read_text().replace("[arch.modules.foot]", "[arch.modules.unknown]")
        self.manifest.write_text(s)
        with self.assertRaisesRegex(ValueError, "Module package mapping mismatch"):
            self.resolve()

    def test_package_source_conflict(self):
        self.manifest.write_text(self.manifest.read_text().replace(
            '    "brave-bin",\n', '    "brave-bin",\n    "foot",\n'))
        with self.assertRaisesRegex(ValueError, "Conflicting package sources"):
            self.resolve()

    def test_duplicate_package_rejected(self):
        self.manifest.write_text(self.manifest.read_text().replace(
            '    "foot",\n', '    "foot",\n    "foot",\n'))
        with self.assertRaisesRegex(ValueError, "duplicate entries"):
            self.resolve()

    def test_kernel_mapping_required(self):
        p = self.root / "linux/selections.toml"
        p.write_text(p.read_text().replace("kernels = []", 'kernels = ["linux-unmapped"]'))
        with self.assertRaisesRegex(ValueError, "Unknown kernel mapping"):
            self.resolve()

    def test_read_only_cli(self):
        result = subprocess.run(["python3", str(self.root / "linux/tools/resolve.py"), "--all"],
                                check=True, capture_output=True, text=True)
        self.assertEqual(set(json.loads(result.stdout)), {"desktop", "laptop", "vm"})


if __name__ == "__main__":
    unittest.main()
