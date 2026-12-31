"""Greeter display adapter tests; no sudo, actual display changes, or service restart."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import sddm_display as display


class SddmDisplayTests(unittest.TestCase):
    def test_profile_is_source_of_saved_mode(self):
        source = ROOT / "hardware/vm/monitors.lua"
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            target = root / "hardware/vm/monitors.lua"
            target.parent.mkdir(parents=True)
            text = source.read_text()
            mode, rate = display.vm_mode(ROOT)
            target.write_text(text.replace(f"{mode}@{rate}", "2560x1440@75"))
            self.assertEqual(display.vm_mode(root), ("2560x1440", "75"))
            target.write_text(text.replace(f"{mode}@{rate}", "preferred"))
            self.assertEqual(display.vm_mode(root), ("", ""))
            target.write_text(text.replace(f"{mode}@{rate}", "1920x1080@60;bad"))
            with self.assertRaises(ValueError):
                display.vm_mode(root)

    def run_hook(self, query, vm=True, fail_mode=False, mode="1920x1080", rate="60"):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            log = directory / "calls"
            log.touch()
            query_file = directory / "query"
            query_file.write_text(query)
            programs = {
                "/usr/share/sddm/scripts/Xsetup": 'printf "stock\\n" >> "$LOG"\n',
                "/usr/bin/systemd-detect-virt": "exit " + ("0" if vm else "1") + "\n",
                "/usr/bin/logger": 'printf "logger %s\\n" "$*" >> "$LOG"\n',
                "/usr/bin/xrandr": '''if [ "$1" = "--query" ]; then cat "$QUERY"; exit 0; fi
printf '%s\\n' "$*" >> "$LOG"
case "$*" in *--mode*) [ "$FAIL_MODE" != 1 ] || exit 1;; esac
''',
            }
            script = display.script_bytes(mode, rate).decode()
            for original, body in programs.items():
                target = directory / Path(original).name
                target.write_text("#!/bin/sh\n" + body)
                target.chmod(0o755)
                # Replace only fixed executable paths in the test copy.
                script = script.replace(original, str(target))
            hook = directory / "hook.sh"
            hook.write_text(script)
            env = {**os.environ, "LOG": str(log), "QUERY": str(query_file),
                   "FAIL_MODE": "1" if fail_mode else "0"}
            subprocess.run(["sh", "-n", str(hook)], check=True)
            subprocess.run(["sh", str(hook)], env=env, check=True)
            return log.read_text()

    def test_saved_supported_mode_on_discovered_output(self):
        log = self.run_hook("Screen 0: minimum 8 x 8\nVirtual-0 connected primary 1280x800+0+0\n"
                            "   1280x800 74.99*+\n   1920x1080 60.00\n")
        self.assertIn("--output Virtual-0 --mode 1920x1080 --rate 60", log)
        self.assertNotIn("--preferred", log)
        self.assertTrue(log.startswith("stock\n"))

    def test_missing_mode_uses_preferred(self):
        log = self.run_hook("Virtual1 connected 1280x800+0+0\n   1280x800 74.99*+\n")
        self.assertIn("--output Virtual1 --preferred", log)
        self.assertNotIn("--mode", log)

    def test_preferred_profile(self):
        log = self.run_hook("Virtual1 connected 1280x800+0+0\n   1280x800 74.99*+\n",
                            mode="", rate="")
        self.assertIn("--output Virtual1 --preferred", log)
        self.assertNotIn("--mode", log)

    def test_failed_mode_uses_preferred(self):
        log = self.run_hook("Virtual1 connected 1280x800+0+0\n   1920x1080 60.00\n", fail_mode=True)
        self.assertIn("--mode 1920x1080", log)
        self.assertIn("--preferred", log)

    def test_no_physical_or_multi_output_changes(self):
        query = "Virtual1 connected 1280x800+0+0\n   1920x1080 60.00\n"
        self.assertNotIn("--output", self.run_hook(query, vm=False))
        self.assertNotIn("--output", self.run_hook(query + "Virtual2 connected\n"))
        self.assertNotIn("--output", self.run_hook("Virtual1 disconnected\n"))

    def test_backend_conflicts(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            system, local = directory / "system", directory / "local"
            system.mkdir()
            local.mkdir()
            stock = directory / "Xsetup"
            stock.touch()
            stock.chmod(0o755)
            with patch.multiple(display, SYSTEM_DIR=system, CONFIG_DIR=local,
                                CONFIG=local / "89-configs-vm-display.conf",
                                LEGACY=directory / "sddm.conf", STOCK=stock), patch.object(display, "root_owned"):
                (system / "default.conf").write_text(f"[General]\nDisplayServer=x11\n[X11]\nDisplayCommand={stock}\n")
                display.check_backend()
                conflict = local / "99-local.conf"
                conflict.write_text("[General]\nDisplayServer=wayland\n")
                with self.assertRaisesRegex(ValueError, "X11"):
                    display.check_backend()
                conflict.write_text("[X11]\nDisplayCommand=/custom/hook\n")
                with self.assertRaisesRegex(ValueError, "Custom"):
                    display.check_backend()
                conflict.write_text(f"[X11]\nDisplayCommand={stock}\n")
                with self.assertRaisesRegex(ValueError, "Higher-priority"):
                    display.check_backend()

    def test_publish_verify_rollback_and_refuse_unowned(self):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            config = directory / "89-configs-vm-display.conf"
            content = display.script_bytes("1920x1080", "60")
            def fake_sudo(*args, capture=False):
                cmd, *parts = map(str, args)
                if cmd == "install":
                    shutil.copyfile(parts[-2], parts[-1])
                    Path(parts[-1]).chmod(int(parts[parts.index("-m")+1], 8))
                elif cmd == "mv":
                    if Path(parts[-1]) == config:
                        self.assertTrue(display.path_for(content).exists())
                    Path(parts[-2]).replace(parts[-1])
                else:
                    return subprocess.run([cmd, *parts], text=True, check=True,
                                          stdout=subprocess.PIPE if capture else None).stdout
            with patch.multiple(display, CONFIG_DIR=directory, CONFIG=config), \
                    patch.object(display, "root_owned"), patch.object(display, "check_backend"), \
                    patch.object(display, "sudo", side_effect=fake_sudo):
                config.write_text("[X11]\nDisplayCommand=/custom\n")
                with self.assertRaisesRegex(ValueError, "unowned"):
                    display.publish(content)
                config.unlink()
                display.publish(content)
                display.verify(content)
                display.publish(content)
                display.rollback()
                self.assertFalse(config.exists())
                self.assertTrue(display.path_for(content).exists())


if __name__ == "__main__":
    unittest.main()
