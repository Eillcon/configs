"""Preset transformation and failure-path tests; no ESP or boot modifications."""
import sys
from pathlib import Path
from unittest.mock import patch
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import boot

K = "linux-cachyos"
PRESET = f'# package preset\nALL_kver="/boot/vmlinuz-{K}"\nPRESETS=(\'default\')\ndefault_image="/boot/initramfs-{K}.img"\n'


class BootTests(unittest.TestCase):
    def test_exact_observed_preset(self):
        result = boot.transform_preset(K, PRESET)
        self.assertIn('# default_image="/boot/initramfs-linux-cachyos.img"', result)
        self.assertIn('default_uki="/boot/EFI/Linux/configs-linux-cachyos.efi"', result)
        self.assertIn('default_cmdline="/etc/kernel/cmdline"', result)
        self.assertEqual(boot.transform_preset(K, result), result)

    def test_lts_separate_target(self):
        changed = boot.transform_preset(K + "-lts", PRESET.replace(K, K + "-lts"))
        self.assertIn("configs-linux-cachyos-lts.efi", changed)
        self.assertNotIn("arch-linux.efi", changed)

    def test_unknown_layout_rejected(self):
        cases = [PRESET.replace("('default')", "('default' 'fallback')"),
                 PRESET + 'default_options="--no-cmdline"\n',
                 PRESET.replace("/boot/vmlinuz-linux-cachyos", "/other/vmlinuz"),
                 PRESET + 'default_uki="/boot/EFI/Linux/arch-linux.efi"\n',
                 PRESET + 'ALL_kver="duplicate"\n',
                 PRESET + 'touch /tmp/something\n']
        for text in cases:
            with self.subTest(text=text), self.assertRaises(ValueError):
                boot.transform_preset(K, text)

    def test_existing_unowned_uki_rejected(self):
        managed = boot.transform_preset(K, PRESET)
        with self.assertRaises(ValueError):
            boot.transform_preset(K, managed.replace(boot.MARKER, "# other"))

    def test_stock_not_targeted(self):
        with self.assertRaises(ValueError):
            boot.uki_path("linux")

    def test_dry_run_no_writes(self):
        p = Path("/etc/mkinitcpio.d/linux-cachyos.preset")
        new = boot.transform_preset(K, PRESET)
        records = [(K, p, PRESET, new, boot.uki_path(K), False)]
        with patch.object(boot, "preflight", return_value=(records, "abc", 1024**3)), patch.object(boot, "run") as run, patch.object(boot, "replace_preset") as replace:
            boot.configure("vm", "dry-run")
            run.assert_not_called()
            replace.assert_not_called()

    def test_generation_failure_restores_only_owned_paths(self):
        p = Path("/etc/mkinitcpio.d/linux-cachyos.preset")
        new = boot.transform_preset(K, PRESET)
        target = boot.uki_path(K)
        records = [(K, p, PRESET, new, target, False)]
        with patch.object(boot, "preflight", return_value=(records, "abc", 1024**3)), patch.object(boot, "root_exists", return_value=False), patch.object(boot, "replace_preset", return_value="/backup"), patch.object(boot, "run") as run:
            run.side_effect = [RuntimeError("build failed"), None, None]
            with self.assertRaisesRegex(RuntimeError, "build failed"):
                boot.configure("vm", "apply")
            self.assertEqual(run.call_args_list[1].args, ("sudo", "rm", "-f", "--", str(target)))
            self.assertEqual(run.call_args_list[2].args, ("sudo", "cp", "--preserve=all", "--", "/backup", str(p)))

    def test_unowned_concurrent_target_not_removed(self):
        p = Path("/etc/mkinitcpio.d/linux-cachyos.preset")
        new = boot.transform_preset(K, PRESET)
        records = [(K, p, PRESET, new, boot.uki_path(K), False)]
        with patch.object(boot, "preflight", return_value=(records, "abc", 1024**3)), patch.object(boot, "root_exists", return_value=True), patch.object(boot, "replace_preset", return_value="/backup"), patch.object(boot, "run") as run:
            with self.assertRaisesRegex(ValueError, "concurrently"):
                boot.configure("vm", "apply")
            self.assertEqual(run.call_count, 1)
            self.assertEqual(run.call_args.args[1], "cp")


if __name__ == "__main__":
    unittest.main()
