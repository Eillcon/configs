import tempfile
import unittest
from pathlib import Path
from test_deploy import ROOT
from appearance.generate import RANGES, PANEL_RANGES
from settings.metadata import appearance_metadata
from display_trial import DisplayTrial


class SettingsTests(unittest.TestCase):
    def test_metadata_matches_resolver_ranges(self):
        metadata = appearance_metadata()
        for group, ranges in (("style", RANGES), ("panel", PANEL_RANGES)):
            fields = {x["key"]: x for x in metadata[group]}
            for key, (low, high) in ranges.items():
                self.assertEqual((fields[key]["minimum"], fields[key]["maximum"]), (low, high))
                self.assertEqual(fields[key]["kind"], "integer")
        self.assertTrue(all(x["description"] for group in metadata.values() for x in group))


class DisplayTrialTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.now = 10
        self.trial = DisplayTrial(Path(temp.name) / "state", clock=lambda: self.now)
        self.live = {"mode": "old"}
        self.persisted = None
        self.armed = None

    def apply(self, value):
        self.live = value

    def persist(self, value):
        self.persisted = value

    def arm(self, token):
        self.assertTrue(self.trial.path.exists())
        self.assertEqual(self.live, {"mode": "old"})
        self.armed = token

    def begin(self):
        return self.trial.begin(self.live, {"mode": "new"}, self.apply, self.apply,
                                arm_watchdog=self.arm, seconds=15)

    def test_cancel_and_stale_token(self):
        token = self.begin()
        self.assertEqual(self.armed, token)
        self.assertFalse(self.trial.cancel("stale", self.apply))
        self.assertEqual(self.live, {"mode": "new"})
        self.assertTrue(self.trial.cancel(token, self.apply))
        self.assertEqual(self.live, {"mode": "old"})
        self.assertFalse(self.trial.path.exists())

    def test_confirm(self):
        token = self.begin()
        self.assertTrue(self.trial.confirm(token, self.persist, self.apply))
        self.assertEqual(self.persisted, self.live)
        self.assertFalse(self.trial.path.exists())

    def test_expire_and_late_confirmation(self):
        token = self.begin()
        self.now += 15
        self.assertFalse(self.trial.confirm(token, self.persist, self.apply))
        self.assertIsNone(self.persisted)
        self.assertEqual(self.live, {"mode": "old"})
        self.begin()
        self.now += 15
        self.assertTrue(self.trial.expire(self.apply))
        self.assertEqual(self.live, {"mode": "old"})

    def test_failed_restore_retains_journal(self):
        token = self.begin()
        def fail(_):
            raise RuntimeError("restore failed")
        with self.assertRaises(RuntimeError):
            self.trial.cancel(token, fail)
        self.assertTrue(self.trial.path.exists())
        self.assertTrue(self.trial.cancel(token, self.apply))

    def test_failed_persist_rolls_back(self):
        token = self.begin()
        def fail(_):
            raise RuntimeError("persist failed")
        with self.assertRaises(RuntimeError):
            self.trial.confirm(token, fail, self.apply)
        self.assertEqual(self.live, {"mode": "old"})
        self.assertFalse(self.trial.path.exists())

    def test_watchdog_expiry(self):
        token = self.begin()
        self.trial.watch(token, self.apply, sleep=lambda _: setattr(self, "now", 25))
        self.assertEqual(self.live, {"mode": "old"})
        self.assertFalse(self.trial.path.exists())
