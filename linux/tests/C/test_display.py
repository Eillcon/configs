"""Offline fixture tests; never contact a compositor."""
import importlib.machinery
import importlib.util
import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch

src = Path(__file__).resolve().parents[2] / "chezmoi/dot_local/bin/executable_display-settings"
loader = importlib.machinery.SourceFileLoader("display_settings", str(src))
spec = importlib.util.spec_from_loader(loader.name, loader)
d = importlib.util.module_from_spec(spec)
loader.exec_module(d)

FIXTURE = """DP-1 "Example monitor"
  Enabled: yes
  Modes:
    1920x1080 px, 179.999000 Hz (preferred, current)
    1920x1080 px, 60.000000 Hz
  Position: 0,0
  Transform: normal
  Scale: 1.000000
HDMI-A-1 "Second monitor"
  Enabled: no
  Modes:
    1280x720 px, 60.000000 Hz (preferred)
"""

class Tests(unittest.TestCase):
    def setUp(self):
        self.outputs = d.parse(FIXTURE)
        self.desired = d.settings(self.outputs)

    def test_parse(self):
        self.assertEqual(self.outputs[0]["mode"], "1920x1080@179.999Hz")
        self.assertEqual(self.outputs[1]["mode"], "1280x720@60.000Hz")
        self.assertFalse(self.outputs[1]["enabled"])
        self.assertEqual(d.arguments(self.desired, self.outputs)[-3:], ["--output", "HDMI-A-1", "--off"])

    def test_reject_unsafe(self):
        self.desired[0]["enabled"] = False
        with self.assertRaises(ValueError):
            d.arguments(self.desired, self.outputs)
        self.desired[0]["enabled"] = True
        self.desired[0]["mode"] = "8000x8000"
        with self.assertRaises(ValueError):
            d.arguments(self.desired, self.outputs)
        with self.assertRaises(ValueError):
            d.arguments(self.desired[:1], self.outputs)

    def test_incomplete_snapshot(self):
        with self.assertRaises(ValueError):
            d.parse(FIXTURE.replace("  Scale: 1.000000\n", ""))

    def test_keep_and_revert(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(d, "query", return_value=self.outputs), \
             patch.object(d, "run") as run, patch.object(d.subprocess, "Popen") as spawn:
            folder = Path(tmp)
            profile = folder / "saved.json"
            first = d.transaction("apply", self.desired, folder, profile)
            token = first["pending"]["token"]
            spawn.assert_called_once()
            self.assertEqual(run.call_count, 3)
            self.assertFalse(profile.exists())
            d.transaction("keep", token, folder, profile)
            self.assertEqual(d.load(profile), self.desired)
            self.assertFalse((folder / "pending.json").exists())
            second = d.transaction("apply", self.desired, folder, profile)
            d.transaction("watch", token, folder, profile)
            self.assertEqual(d.load(folder / "pending.json")["token"], second["pending"]["token"])
            d.transaction("revert", second["pending"]["token"], folder, profile)
            self.assertFalse((folder / "pending.json").exists())

    def test_expired_trial(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(d, "query", return_value=self.outputs), patch.object(d, "run"):
            folder = Path(tmp)
            d.write_json(folder / "pending.json", {"token": "expired", "deadline": time.time() - 1, "previous": self.desired})
            result = d.transaction("read", None, folder, folder / "saved.json")
            self.assertIsNone(result["pending"])
            self.assertFalse((folder / "saved.json").exists())

if __name__ == "__main__":
    unittest.main()
