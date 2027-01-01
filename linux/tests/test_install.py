"""Unit tests for package planning; no actual package transactions."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import install
import resolve
import session_setup


class InstallPlanTests(unittest.TestCase):
    def test_graphical_login_provisions_trusted_publisher_before_enabling(self):
        with patch.object(session_setup.sys, "argv", ["session_setup.py", "--profile", "vm", "--apply"]), \
                patch.object(session_setup.Path, "is_file", return_value=True), \
                patch.object(session_setup.Path, "is_symlink", return_value=False), \
                patch.object(session_setup, "run") as run:
            self.assertEqual(session_setup.main(), 0)
            commands = [call.args for call in run.call_args_list]
            publisher = next(i for i, command in enumerate(commands)
                             if command[-1] == "--apply" and command[1].endswith("sddm_theme.py"))
            enable = commands.index(("sudo", "systemctl", "enable", "sddm.service"))
            self.assertTrue(commands[publisher][1].endswith("sddm_theme.py"))
            self.assertLess(publisher, enable)
            self.assertFalse(any("restart" in command or "start" in command for command in commands))

    def test_desktop_plan_preserves_host_driver_and_boot_policy(self):
        forbidden = {"linux", "linux-cachyos", "linux-cachyos-lts", "limine",
                     "plymouth", "efibootmgr", "btrfs-progs", "nvidia-open-dkms",
                     "mesa", "vulkan-swrast", "vulkan-intel", "vulkan-radeon"}
        for profile in ("vm", "desktop", "laptop"):
            with self.subTest(profile=profile), patch.object(install, "missing_packages", return_value=([], [])):
                plan = install.make_plan(resolve.resolve(ROOT, profile))
                self.assertFalse(forbidden & set(plan["native"]))
                self.assertNotIn("kernels", plan)
                self.assertIn("quickshell", plan["native"])
                self.assertIn("sddm", plan["native"])
                self.assertIn("chezmoi", plan["native"])

    def test_existing_packages_not_reinstalled(self):
        plan = {"native": ["quickshell"], "aur": ["brave-bin"],
                "missing_native": [], "missing_aur": []}
        with patch.object(install, "run") as run, patch.object(install, "verify_packages"), patch.object(install, "install_aur") as aur:
            install.packages_apply(plan)
            run.assert_not_called()
            aur.assert_called_once_with([])

    def test_only_missing_packages_installed_without_system_upgrade(self):
        plan = {"native": ["quickshell", "chezmoi"], "aur": [],
                "missing_native": ["quickshell"], "missing_aur": []}
        with patch.object(install, "run") as run, patch.object(install, "verify_packages"), patch.object(install, "install_aur"):
            install.packages_apply(plan)
            run.assert_called_once_with("sudo", "pacman", "-S", "--needed", "--", "quickshell")

    def test_aur_build_tools_only_when_required(self):
        resolved = {"packages": {"native": ["quickshell"], "aur": ["brave-bin"]}}
        with patch.object(install, "missing_packages", side_effect=[([], ["brave-bin"]), (["base-devel"], ["brave-bin"])]):
            plan = install.make_plan(resolved)
            self.assertIn("base-devel", plan["missing_native"])


if __name__ == "__main__":
    unittest.main()
