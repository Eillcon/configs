import os
from pathlib import Path
import pty
import select
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux"))
from noctalia import foot_live

CONF = """[colors-dark]
foreground=123456
background=223344
alpha=0.8
cursor=223344 abcdef
selection-background=998877
selection-foreground=665544
""" + "".join(f"{mode}{i}=010203\n" for mode in ("regular", "bright") for i in range(8))

class FootLiveTests(unittest.TestCase):
    def test_payload(self):
        data = foot_live.payload(CONF)
        self.assertIn(b"\x1b]10;#123456\x1b\\", data)
        self.assertIn(b"\x1b]11;rgba:22/33/44/cc\x1b\\", data)
        self.assertIn(b"\x1b]12;#abcdef\x1b\\", data)
        self.assertIn(b"\x1b]17;#998877\x1b\\", data)
        self.assertEqual(data.count(b"\x1b]4;"), 16)
        with self.assertRaises(ValueError):
            foot_live.payload(CONF.replace("123456", "not-a-color"))

    def test_only_exact_profile_config(self):
        with tempfile.TemporaryDirectory() as td:
            pid = Path(td)
            (pid / "comm").write_text("foot\n")
            cfg = pid / "foot.ini"
            (pid / "cmdline").write_bytes(b"foot\0-c\0" + os.fsencode(cfg) + b"\0zsh\0")
            self.assertTrue(foot_live.owns_profile(pid, cfg, os.getuid()))
            self.assertFalse(foot_live.owns_profile(pid, pid / "unrelated.ini", os.getuid()))
            (pid / "comm").write_text("other\n")
            self.assertFalse(foot_live.owns_profile(pid, cfg, os.getuid()))

    def test_real_pty_receives_escape_output(self):
        # Real Linux PTY and fdinfo, synthetic process identity; no installed
        # Foot binary or live Wayland session needed by the test.
        master, slave = pty.openpty()
        try:
            path = Path(os.ttyname(slave))
            info = Path(f"/proc/self/fdinfo/{master}")
            if foot_live.tty_index(info.read_text()) is None:
                self.skipTest("Kernel does not expose PTY index")
            self.assertEqual(foot_live.tty_index(info.read_text()), int(path.name))
            with tempfile.TemporaryDirectory() as td:
                root = Path(td)
                cfg = root / "foot.ini"
                cfg.write_text(CONF)
                pid = root / "123"
                (pid / "fdinfo").mkdir(parents=True)
                (pid / "comm").write_text("foot\n")
                (pid / "cmdline").write_bytes(b"foot\0-c\0" + os.fsencode(cfg) + b"\0")
                (pid / "fdinfo/7").write_text(info.read_text())
                other = root / "456"
                (other / "fdinfo").mkdir(parents=True)
                (other / "comm").write_text("foot\n")
                (other / "cmdline").write_bytes(b"foot\0-c\0/other.ini\0")
                (other / "fdinfo/7").write_text(info.read_text())
                self.assertEqual(foot_live.refresh(cfg, proc=root), (1, 0))
                self.assertTrue(select.select([master], [], [], 1)[0])
                self.assertEqual(os.read(master, 4096), foot_live.payload(CONF))
                preview = CONF.replace("123456", "aabbcc")
                self.assertEqual(foot_live.refresh(cfg, proc=root, appearance=preview), (1, 0))
                self.assertTrue(select.select([master], [], [], 1)[0])
                self.assertEqual(os.read(master, 4096), foot_live.payload(preview))
                self.assertEqual(cfg.read_text(), CONF)
        finally:
            os.close(master)
            os.close(slave)
