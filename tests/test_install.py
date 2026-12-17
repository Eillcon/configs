"""Read-only installer tests. Pacman, sudo, Git builds and deployment are mocked."""
import contextlib
import io
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch, Mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import install


class GraphicsTests(unittest.TestCase):
    def plan(self, profile, packages):
        return {"profile": profile, "packages": {"native": packages, "aur": []}}

    def test_vm_no_physical_driver(self):
        plan = self.plan("vm", ["mesa", "vulkan-swrast", "zed"])
        self.assertEqual(install.graphics_plan(plan, {("0x1af4", "0x1050")}, {}, set()),
                         {"mesa", "vulkan-swrast", "zed"})
        self.assertFalse(install.needs_multilib(set(plan["packages"]["native"])))

    def test_desktop_two_stock_kernels(self):
        result = install.graphics_plan(self.plan("desktop", ["steam", "nvidia-utils"]),
                                       {("0x10de", "0x2803")}, {"a": "linux", "b": "linux-lts"},
                                       {"linux", "linux-lts"})
        self.assertTrue({"nvidia-open", "nvidia-open-lts", "lib32-nvidia-utils"} <= result)

    def test_cachyos_dkms_requires_matching_headers(self):
        result = install.graphics_plan(self.plan("desktop", ["nvidia-utils"]),
                                       {("0x10de", "0x2805")}, {"a": "linux-cachyos"},
                                       {"linux-cachyos"})
        self.assertTrue({"nvidia-open-dkms", "linux-cachyos-headers"} <= result)
        self.assertNotIn("linux", result)
        with self.assertRaisesRegex(ValueError, "matching headers"):
            install.nvidia_plan({"a": "linux-custom"}, {"linux-custom"}, set(), None)

    def test_existing_custom_module_preserved(self):
        with patch.object(install, "nvidia_version", return_value="620.85.02"):
            self.assertEqual(install.nvidia_plan({"a": "linux-cachyos"},
                                               {"linux-cachyos"}, set(), "620.85.02"), set())

    def test_dkms_preserved_on_stock(self):
        self.assertEqual(install.nvidia_plan({"a": "linux"}, {"linux", "nvidia-open-dkms"},
                                           set(), None),
                         {"nvidia-open-dkms", "linux-headers"})

    def test_laptop_intel_amd(self):
        plan = self.plan("laptop", ["steam"])
        result = install.graphics_plan(plan, {("0x8086", "0x1234"), ("0x1002", "0x5678")}, {}, set())
        self.assertTrue({"mesa", "lib32-mesa", "vulkan-intel", "vulkan-radeon",
                         "lib32-vulkan-intel", "lib32-vulkan-radeon"} <= result)
        self.assertNotIn("nvidia-utils", result)

    def test_gpu_mismatch_and_unknown(self):
        for device in [("0x8086", "0x1234"), ("0x10de", "0x1234")]:
            with self.assertRaises(ValueError):
                install.graphics_plan(self.plan("desktop", ["nvidia-utils"]), {device}, {}, set())
        with self.assertRaises(ValueError):
            install.nvidia_plan({}, set(), set(), None)

    def test_sysfs_filters_non_graphics(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            for i, cls in enumerate(("0x030000", "0x040300")):
                p = root / str(i)
                p.mkdir()
                (p / "class").write_text(cls)
                (p / "vendor").write_text("0x10de")
                (p / "device").write_text("0x2803")
            self.assertEqual(install.gpu_devices(root), {("0x10de", "0x2803")})

    def test_multilib_config_only_changes_standard_stanza(self):
        before = "[core]\nInclude = /etc/pacman.d/mirrorlist\n#[multilib]\n#Include = /etc/pacman.d/mirrorlist\n"
        after = install.multilib_config(before)
        self.assertEqual(after, before.replace("#[multilib]", "[multilib]").replace("#Include", "Include"))
        for invalid in ("#[multilib]\n#Server = custom\n", "[multilib]\n", ""):
            with self.assertRaises(ValueError):
                install.multilib_config(invalid)

    def test_nvidia_module_version_verification(self):
        with patch.object(install, "installed_packages", return_value={"nvidia-utils", "linux"}), \
             patch.object(install, "output", return_value="nvidia-utils 1:620.85.02-4"), \
             patch.object(install, "kernel_releases", return_value={"a": "linux"}), \
             patch.object(install, "nvidia_version", return_value="620.85.02") as mod:
            install.verify_nvidia({"nvidia-utils"})
            mod.return_value = "older"
            with self.assertRaisesRegex(ValueError, "does not match"):
                install.verify_nvidia({"nvidia-utils"})


class InstallerTests(unittest.TestCase):
    def setUp(self):
        self.installed = {"git"}
        self.plan = {"profile": "vm", "packages": {"native": ["git", "foot"], "aur": ["brave-bin"]}}
        self.commands = []
        self.mock_run = Mock(side_effect=self.run_command)
        replacements = {
            "installed_packages": lambda: set(self.installed),
            "resolve": lambda *args: self.plan,
            "configured_repos": lambda: {"core", "extra"},
            "gpu_devices": lambda: set(),
            "kernel_releases": lambda *args: {},
            "run": self.mock_run,
        }
        for key, val in replacements.items():
            p = patch.object(install, key, val)
            p.start()
            self.addCleanup(p.stop)
        for target, result in [("os.geteuid", 1000), ("platform.machine", "x86_64"),
                               ("platform.freedesktop_os_release", {"ID": "arch"}),
                               ("shutil.which", "/usr/bin/paru")]:
            p = patch("install." + target, return_value=result)
            p.start()
            self.addCleanup(p.stop)

    def run_command(self, *args, **kwargs):
        self.commands.append(args)
        if args[:2] == ("sudo", "pacman") and "--" in args:
            self.installed.update(args[args.index("--") + 1:])
        if args[0] == "paru":
            self.installed.update(args[args.index("--") + 1:])
        return Mock(returncode=0)

    def invoke(self, *args):
        with patch.object(sys, "argv", ["install.py", "--profile", "vm", *args]), \
             contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            return install.main()

    def test_preview_is_read_only(self):
        self.assertEqual(self.invoke("--dry-run"), 0)
        self.assertEqual(self.commands, [])

    def test_apply_installs_missing_only_then_deploys(self):
        self.assertEqual(self.invoke("--apply", "--aur-helper", "paru"), 0)
        self.assertEqual(self.commands[0], ("sudo", "pacman", "-Syu", "--needed", "--", "base-devel", "foot"))
        self.assertEqual(self.commands[1], ("paru", "-S", "--needed", "--", "brave-bin"))
        self.assertTrue(self.commands[2][1].endswith("tools/deploy.py"))
        self.commands.clear()
        self.assertEqual(self.invoke("--apply", "--aur-helper", "paru"), 0)
        self.assertEqual(len(self.commands), 1)
        self.assertTrue(self.commands[0][1].endswith("tools/deploy.py"))
        self.commands.clear()
        self.assertEqual(self.invoke("--verify"), 0)
        self.assertEqual(self.commands, [])

    def test_failure_prevents_deployment(self):
        self.mock_run.side_effect = subprocess.CalledProcessError(1, ["pacman"])
        self.assertEqual(self.invoke("--apply", "--aur-helper", "paru"), 1)
        self.assertEqual(self.mock_run.call_count, 1)

    def test_multilib_guard(self):
        self.plan["packages"]["native"].append("steam")
        self.assertEqual(self.invoke("--apply", "--aur-helper", "paru"), 1)
        self.assertEqual(self.commands, [])

    def test_verify_fails_when_missing(self):
        self.assertEqual(self.invoke("--verify"), 1)
        self.assertEqual(self.commands, [])

    def test_manual_review_before_build(self):
        def manual_run(*args, **kwargs):
            self.commands.append(args)
            if args[0] == "makepkg":
                self.installed.add("brave-bin")
        with patch.object(install, "run", side_effect=manual_run), \
             patch("builtins.input", return_value="y") as confirmation, \
             contextlib.redirect_stdout(io.StringIO()):
            install.install_aur({"brave-bin"})
        confirmation.assert_called_once()
        self.assertEqual(self.commands[0][:3], ("git", "clone", "--"))
        self.assertEqual(self.commands[1], ("makepkg", "--syncdeps", "--install", "--needed"))

    def test_declined_aur_review_does_not_build(self):
        with patch("builtins.input", return_value="n"), contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaisesRegex(ValueError, "declined"):
                install.install_aur({"brave-bin"})
        self.assertEqual(len(self.commands), 1)
        self.assertEqual(self.commands[0][:3], ("git", "clone", "--"))

    def test_multilib_explicit_enable(self):
        self.plan["packages"]["native"].append("steam")
        with patch.object(install, "enable_multilib") as enable:
            self.assertEqual(self.invoke("--apply", "--aur-helper", "paru", "--enable-multilib"), 0)
        enable.assert_called_once()
        self.assertIn("steam", self.commands[0])

    def test_packages_only(self):
        self.assertEqual(self.invoke("--apply", "--aur-helper", "paru", "--packages-only"), 0)
        self.assertEqual(len(self.commands), 2)


if __name__ == "__main__":
    unittest.main()
