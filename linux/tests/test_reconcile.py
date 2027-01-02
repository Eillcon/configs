"""Desktop reconciliation; all system mutations mocked."""
import contextlib
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import deploy
import install
import system_reconcile
import quickshell_compat


class ReconcileTests(unittest.TestCase):
    def test_profile_detection(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            chassis = root / "chassis"
            chassis.write_text("10")
            self.assertEqual(install.detect_profile(True, chassis, root), "vm")
            self.assertEqual(install.detect_profile(False, chassis, root), "laptop")
            chassis.write_text("3")
            self.assertEqual(install.detect_profile(False, chassis, root), "desktop")

    def test_default_entrypoint_reconciles_desktop_only(self):
        with tempfile.TemporaryDirectory() as temp, contextlib.ExitStack() as stack:
            home = Path(temp)
            plan = {"native": ["quickshell"], "aur": [], "missing_native": [], "missing_aur": [], "unavailable_native": []}
            for obj, name, val in (
                (install.sys, "argv", ["install.py"]),
                (install.os, "geteuid", lambda: 1000),
                (install.platform, "freedesktop_os_release", lambda: {"ID": "cachyos"}),
                (install.platform, "machine", lambda: "x86_64")):
                stack.enter_context(patch.object(obj, name, val))
            mocks = {}
            for obj, name, val in (
                (install, "is_vm", True), (install, "installed_packages", set()),
                (install, "make_plan", plan), (install, "confirm", True),
                (install, "graphical_preflight", None), (install, "graphical", None),
                (deploy, "safe_live_home", home), (install, "packages_apply", None),
                (install, "deploy_home", None), (quickshell_compat, "reconcile", False), (system_reconcile, "login_shell", None),
                (system_reconcile, "mise", None), (system_reconcile, "services", []),
                (install.shutil, "which", "/usr/bin/sudo")):
                mocks[name] = stack.enter_context(patch.object(obj, name, return_value=val))
            with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(install.main(), 0)
            mocks["confirm"].assert_not_called()
            mocks["packages_apply"].assert_called_once()
            mocks["reconcile"].assert_called_once_with(repair=True)
            self.assertEqual(mocks["deploy_home"].call_count, 2)
            mocks["graphical"].assert_called_once_with("vm", verify=False)
            mocks["services"].assert_called_once()
            self.assertIn("OS provisioning remains", out.getvalue())

    def test_arch_is_rejected_without_side_effects(self):
        with patch.object(install.sys, "argv", ["install.py"]), patch.object(install.os, "geteuid", return_value=1000), patch.object(install.platform, "freedesktop_os_release", return_value={"ID": "arch"}), patch.object(install, "packages_apply") as apply, contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(install.main(), 1)
        apply.assert_not_called()

    def test_existing_aur_package_skips_clone(self):
        with patch.object(install, "run") as run, patch.object(install, "installed_packages", return_value={"example"}):
            install.install_aur(["example"])
        run.assert_not_called()

    def test_cpull_uses_same_engine(self):
        aliases = (ROOT / "linux/components/zsh/aliases.zsh").read_text()
        self.assertIn('./linux/install.sh --pull "$@"', aliases)
        self.assertIn('git -C "$directory/.." pull --ff-only', (ROOT / "linux/install.sh").read_text())

    def test_network_conflict_preserves_existing_manager(self):
        with patch.object(system_reconcile, "active", side_effect=lambda name: name == "systemd-networkd.service"), patch.object(system_reconcile, "enabled", return_value=False), patch.object(system_reconcile, "ensure_enabled") as enable:
            warnings = system_reconcile.services({"native": ["networkmanager", "bluez", "pipewire"]})
            self.assertIn("systemd-networkd", warnings[0])
            self.assertFalse(any(call.args[0] == "NetworkManager.service" for call in enable.call_args_list))

if __name__ == "__main__":
    unittest.main()
