"""Limine menu, migration and privilege boundary tests (no root or ESP writes)."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import limine
import limine_system as system
import deploy

THEME = {"background": "#121212", "text": "#eeeeee", "accent": "#12abcd", "wallpaper": "a" * 64}
ENTRIES = r"""BootCurrent: 0001
BootOrder: 0001,0003
Boot0001* Linux Boot Manager HD(1,GPT,abc)/File(\EFI\systemd\systemd-bootx64.efi)
Boot0003* Other HD(1,GPT,abc)/File(\EFI\BOOT\BOOTX64.EFI)
Boot0007* Configs Limine HD(1,GPT,abc)/File(\EFI\configs-limine\limine_x64.efi)
"""

class LimineTests(unittest.TestCase):
    def test_menu_order_and_fixed_paths(self):
        text = system.menu(THEME, ["20261231230000"]).decode()
        self.assertTrue(text.startswith(system.MARKER))
        self.assertIn("default_entry: 1", text)
        self.assertLess(text.index("/CachyOS\n"), text.index("/CachyOS LTS\n"))
        for path in ("configs-linux-cachyos.efi", "configs-linux-cachyos-lts.efi",
                     "systemd-bootx64.efi", "snapshot-20261231230000.efi"):
            self.assertIn(path, text)
        self.assertIn("term_foreground_bright: 12abcd", text)
        self.assertIn("wallpaper.jpg", text)
        self.assertNotIn("cmdline:", text)

    def test_injection_rejected(self):
        for field, value in (("text", "#123456\nprotocol: bios"),
                             ("wallpaper", "../../etc/passwd"), ("accent", 1)):
            with self.subTest(field=field), self.assertRaises(ValueError):
                system.menu({**THEME, field: value})
        with self.assertRaises(ValueError):
            system.menu({**THEME, "boot": "evil"})
        with self.assertRaises(ValueError):
            system.menu(THEME, ["../../evil"])

    def test_firmware_order_and_recovery(self):
        self.assertEqual(system.entry_id(ENTRIES), "0007")
        self.assertEqual(system.systemd_entry(ENTRIES), "0001")
        self.assertEqual(system.choose_default(ENTRIES, "0007"), "0007,0001,0003")
        with self.assertRaises(ValueError):
            system.entry_id(ENTRIES.replace("limine_x64.efi", "evil.efi"))

    def test_register_does_not_change_order(self):
        before = "\n".join(ENTRIES.splitlines()[:-1])
        with patch.object(system, "boot_entries", side_effect=[before, ENTRIES]), patch.object(system, "run", side_effect=["/dev/vda1", "vda", "1", ""]) as run:
            self.assertEqual(system.register(), "0007")
            self.assertIn("--create-only", run.call_args.args)
            self.assertNotIn("--bootorder", run.call_args.args)

    def test_snapshot_root_changes_only(self):
        cmd = "root=UUID=abc rootflags=subvol=@,compress=zstd quiet splash rw"
        result = system.snapshot_cmdline(cmd, 271)
        self.assertIn("rootflags=compress=zstd,subvolid=271", result)
        self.assertIn("quiet splash", result)
        self.assertNotIn("subvol=@", result)
        text = "UUID=abc / btrfs rw,subvol=/@ 0 0\nUUID=abc /home btrfs rw,subvol=/@home 0 0\nUUID=def /boot vfat rw,umask=0077 0 2\n"
        fstab = system.snapshot_fstab(text, 271)
        self.assertIn("rw,subvolid=271", fstab)
        self.assertIn("UUID=abc /home btrfs rw,subvol=/@home 0 0", fstab)
        self.assertIn("umask=0077,ro", fstab)
        with self.assertRaises(ValueError):
            system.snapshot_cmdline("quiet splash", 271)

    def test_theme_request_uses_committed_appearance(self):
        with tempfile.TemporaryDirectory() as home:
            home = Path(home)
            state = home / ".configs-rework-state"
            state.mkdir(mode=0o700)
            (state / "state.json").write_text(json.dumps({"theme": "f40", "wallpaper": "iss"}))
            (state / "appearance-preview.json").write_text('{"theme":"pantheon"}')
            expected = limine.hashlib.sha256((ROOT / "linux/appearance/wallpapers/iss.webp").read_bytes()).hexdigest()
            self.assertEqual(limine.request(ROOT, home)["wallpaper"], expected)

    def test_no_implicit_migration_in_cpull(self):
        with patch.object(limine, "HELPER", Path("/nonexistent-configs-limine")):
            with patch.object(limine, "provision") as provision:
                limine.sync_committed(ROOT, Path("/unused"), provision_updates=True)
                provision.assert_not_called()

    def test_hook_and_installer_wiring(self):
        for target in ("limine", "linux-cachyos", "linux-cachyos-lts", "mkinitcpio"):
            self.assertIn("Target = " + target, limine.HOOK_DATA.decode())
        self.assertIn("When = PostTransaction", limine.HOOK_DATA.decode())
        self.assertIn("manage refresh", limine.HOOK_DATA.decode())
        self.assertIn('"limine.py"', (ROOT / "linux/tools/install.py").read_text())
        self.assertIn("sync_boot_theme", (ROOT / "linux/tools/deploy.py").read_text())

if __name__ == "__main__":
    unittest.main()
