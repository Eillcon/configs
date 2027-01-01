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
    def plan(self, profile, devices, vm=False, installed=None, kernels=None):
        return install.make_plan(resolve.resolve(ROOT, profile), set(devices), vm,
                                 installed or set(), kernels or {"6.12": "linux"})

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

    def test_confirmed_kernel_selection(self):
        p = self.plan("vm", {("0x1af4", "0x1050")}, True)
        self.assertEqual(p["kernels"], ["linux-cachyos", "linux-cachyos-lts"])
        for k in p["kernels"]:
            self.assertIn(k, p["native"])
            self.assertIn(k + "-headers", p["native"])
        self.assertNotIn("linux-cachyos-rt-bore", p["native"])
        self.assertIn("pahole", p["native"])

    def test_virtual_profile(self):
        p = self.plan("vm", {("0x80ee", "0xbeef")}, True)
        self.assertIn("mesa", p["native"])
        self.assertIn("vulkan-swrast", p["native"])
        self.assertIn("xorg-xrandr", p["native"])
        self.assertIn("base-devel", p["native"])
        self.assertFalse(p["multilib"])

    def test_vm_on_physical_rejected(self):
        with self.assertRaisesRegex(ValueError, "virtual machine"):
            self.plan("vm", {("0x10de", "0x2803")})

    def test_vm_passthrough_rejected(self):
        with self.assertRaisesRegex(ValueError, "passthrough"):
            self.plan("vm", {("0x10de", "0x2803")}, True)

    def test_physical_profile_in_vm_rejected(self):
        with self.assertRaisesRegex(ValueError, "VM profile"):
            self.plan("desktop", {("0x80ee", "0xbeef")}, True)

    def test_nvidia_all_kernels_headers(self):
        p = self.plan("desktop", {("0x10de", "0x2803")})
        for pkg in ("nvidia-open-dkms", "linux-headers", "linux-cachyos-headers",
                    "linux-cachyos-lts-headers", "lib32-nvidia-utils"):
            self.assertIn(pkg, p["native"])
        self.assertTrue(p["multilib"])

    def test_nvidia_other_device_fails(self):
        with self.assertRaisesRegex(ValueError, "not approved"):
            self.plan("desktop", {("0x10de", "0x9999")})

    def test_nvidia_prebuilt_driver_conflict(self):
        for pkg in ("nvidia-open", "linux-cachyos-nvidia-open"):
            with self.subTest(pkg=pkg), self.assertRaisesRegex(ValueError, "incompatible"):
                self.plan("desktop", {("0x10de", "0x2803")}, installed={pkg})

    def test_nvidia_unknown_existing_kernel(self):
        with self.assertRaisesRegex(ValueError, "Unknown installed kernel"):
            self.plan("desktop", {("0x10de", "0x2803")}, kernels={"6.12": "custom"})

    def test_laptop_intel(self):
        p = self.plan("laptop", {("0x8086", "0x1234")})
        self.assertIn("vulkan-intel", p["native"])
        self.assertNotIn("xorg-xrandr", p["native"])
        self.assertIn("lib32-vulkan-intel", p["native"])
        self.assertNotIn("nvidia-utils", p["native"])

    def test_laptop_amd(self):
        p = self.plan("laptop", {("0x1002", "0x1234")})
        self.assertIn("vulkan-radeon", p["native"])
        self.assertIn("lib32-vulkan-radeon", p["native"])

    def test_amd_desktop_does_not_install_nvidia(self):
        plan = self.plan("desktop", {("0x1002", "0x1234")})
        self.assertIn("vulkan-radeon", plan["native"])
        self.assertNotIn("nvidia-utils", plan["native"])

    def test_unknown_gpu(self):
        with self.assertRaisesRegex(ValueError, "Unknown graphics"):
            self.plan("laptop", {("0xffff", "0x9999")})


if __name__ == "__main__":
    unittest.main()
