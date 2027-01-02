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
                patch.object(session_setup, "status", side_effect=["disabled", "multi-user.target"]), \
                patch.object(session_setup, "run") as run:
            self.assertEqual(session_setup.main(), 0)
            commands = [call.args for call in run.call_args_list]
            publisher = next(i for i, command in enumerate(commands)
                             if command[-1] == "--apply" and command[1].endswith("sddm_theme.py"))
            enable = commands.index(("sudo", "systemctl", "enable", "sddm.service"))
            self.assertTrue(commands[publisher][1].endswith("sddm_theme.py"))
            self.assertLess(publisher, enable)
            self.assertFalse(any("restart" in command or "start" in command for command in commands))

    def test_existing_graphical_login_does_not_request_sudo(self):
        with patch.object(session_setup.sys, "argv", ["session_setup.py", "--profile", "vm", "--apply"]), \
                patch.object(session_setup.Path, "is_file", return_value=True), \
                patch.object(session_setup.Path, "is_symlink", return_value=False), \
                patch.object(session_setup, "status", side_effect=["enabled", "graphical.target"]), \
                patch.object(session_setup, "run") as run:
            self.assertEqual(session_setup.main(), 0)
            self.assertFalse(any(call.args[0] == "sudo" for call in run.call_args_list))
            self.assertTrue(any(command.args[-1] == "--apply" and command.args[1].endswith("sddm_theme.py") for command in run.call_args_list))

    def test_approve_missing_packages_only_when_needed(self):
        with patch.object(install, "confirm", return_value=False) as confirm:
            install.approve_missing_packages({"missing_native": [], "missing_aur": []})
            confirm.assert_not_called()
            with self.assertRaisesRegex(ValueError, "Installation declined"):
                install.approve_missing_packages({"missing_native": ["foot"], "missing_aur": []})
            confirm.assert_called_once_with("Install the missing desktop packages listed above?", accepted=False)

    def test_aur_review_remains_interactive(self):
        with patch.object(install, "confirm", return_value=True), patch.object(install.sys.stdin, "isatty", return_value=False):
            with self.assertRaisesRegex(ValueError, "AUR review requires interactive terminal"):
                install.approve_missing_packages({"missing_native": [], "missing_aur": ["brave-bin"]}, accepted=True)

    def test_desktop_plan_leaves_drivers_and_boot_to_distribution(self):
        for profile in ("vm", "desktop", "laptop"):
            resolved = resolve.resolve(ROOT, profile)
            with patch.object(install, "repository_has", return_value=True), patch.object(install, "dependency_installed", return_value=False):
                plan = install.make_plan(resolved, profile == "vm", set())
            self.assertFalse(set(plan["native"]) & {"mesa", "vulkan-swrast", "nvidia-open-dkms", "linux-cachyos", "linux-cachyos-headers", "plymouth", "limine", "btrfs-progs", "power-profiles-daemon"})
            self.assertIn("hyprland", plan["native"])
            self.assertIn("brave-bin", plan["repository_packages"])
            self.assertEqual(plan["missing_aur"], [])
            self.assertEqual("steam" in plan["native"], profile != "vm")

    def test_cachyos_latex_dependency_uses_repository_package_name(self):
        resolved = resolve.resolve(ROOT, "vm")
        unavailable = {"python-lark", "bibata-cursor-theme-bin", "whitesur-icon-theme"}
        with patch.object(install, "repository_has", side_effect=lambda name: name not in unavailable), \
                patch.object(install, "dependency_installed", return_value=False):
            plan = install.make_plan(resolved, True, set())
        self.assertIn("python-lark-parser", plan["missing_native"])
        self.assertNotIn("python-lark", plan["native"])
        self.assertEqual(plan["unavailable_native"], [])
        self.assertEqual(plan["missing_aur"], ["bibata-cursor-theme-bin", "whitesur-icon-theme"])

    def test_invalid_virtual_profile(self):
        for profile, virtual in (("vm", False), ("desktop", True)):
            with self.assertRaisesRegex(ValueError, "virtualization"):
                install.make_plan(resolve.resolve(ROOT, profile), virtual, set())

    def test_native_preferred_aur_fallback_and_existing_packages(self):
        resolved = {"profile": "vm", "packages": {"native": ["hyprland"], "aur": ["brave-bin", "bibata-cursor-theme-bin", "whitesur-icon-theme"]}}
        with patch.object(install, "repository_has", side_effect=lambda n: n != "bibata-cursor-theme-bin"), patch.object(install, "dependency_installed", side_effect=lambda n, installed: n in installed):
            plan = install.make_plan(resolved, True, {"hyprland", "whitesur-icon-theme"})
        self.assertEqual(plan["missing_native"], ["base-devel", "brave-bin"])
        self.assertEqual(plan["missing_aur"], ["bibata-cursor-theme-bin"])
        self.assertEqual(plan["unavailable_native"], [])

    def test_unavailable_native_stops_before_sudo(self):
        plan = {"unavailable_native": ["hyprland"]}
        with patch.object(install, "run") as run, self.assertRaisesRegex(ValueError, "unavailable"):
            install.packages_apply(plan)
        run.assert_not_called()

    def test_existing_desktop_runs_no_package_transaction(self):
        plan = {"unavailable_native": [], "missing_native": [], "missing_aur": [], "native": ["hyprland"], "aur": []}
        with patch.object(install, "run") as run, patch.object(install, "verify_packages"), patch.object(install, "confirm") as confirm:
            install.packages_apply(plan)
        run.assert_not_called()
        confirm.assert_not_called()

    def test_install_only_missing_packages_without_refresh(self):
        from types import SimpleNamespace
        plan = {"unavailable_native": [], "missing_native": ["hyprland"], "missing_aur": [], "native": ["hyprland"], "aur": []}
        with patch.object(install.Path, "exists", return_value=False), patch.object(install, "run") as run, patch.object(install, "verify_packages"), patch.object(install.subprocess, "run", return_value=SimpleNamespace(returncode=1, stdout="", stderr="")):
            install.packages_apply(plan, system_updated=True)
        run.assert_called_once_with("sudo", "pacman", "-S", "--needed", "--", "hyprland")

    def test_pending_os_updates_and_legacy_hook_block_transaction(self):
        from types import SimpleNamespace
        plan = {"unavailable_native": [], "missing_native": ["hyprland"], "missing_aur": []}
        for old_hook in (False, True):
            with patch.object(install.Path, "exists", return_value=old_hook), patch.object(install, "run") as run, patch.object(install.subprocess, "run", return_value=SimpleNamespace(returncode=0, stdout="linux 1 -> 2", stderr="")), self.assertRaisesRegex(ValueError, "Pending system updates|Legacy configs boot hook"):
                install.packages_apply(plan, system_updated=True)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
