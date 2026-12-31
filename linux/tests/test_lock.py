"""Mocked lock helper lifecycle tests; never acquire a real session lock."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "linux/quickshell/lock.sh"
REVISION = "a" * 64


class LockHelperTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.runtime = self.home / "runtime"
        self.runtime.mkdir()
        self.bin = self.home / "bin"
        self.bin.mkdir()
        directory = self.home / ".config/quickshell/personal"
        (directory / "core").mkdir(parents=True)
        (directory / "core/Settings.qml").write_text(f'    readonly property string codeRevision: "{REVISION}"\n')
        (directory / "lock-trial.qml").touch()
        self.log = self.home / "calls"
        self.log.touch()
        self.ready = self.home / "ready"
        self.env = {**os.environ, "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.runtime),
                    "WAYLAND_DISPLAY": "wayland-test", "PATH": str(self.bin) + os.pathsep + os.environ["PATH"],
                    "TEST_REVISION": REVISION}
        self.mock("pgrep", 'exit "${MOCK_PGREP:-1}"')
        self.mock("hyprlock", 'echo recovery >> "$HOME/calls"')
        self.mock("qs", r'''
case "$1" in
    ipc)
        [ "$7" = wayland-test ] || exit 1
        echo "$6" >> "$HOME/calls"
        [ -f "$HOME/ready" ] || exit 1
        case "$6" in
            request) echo 1 ;;
            secured) echo "${MOCK_SECURED:-1}" ;;
            revision) cat "$HOME/ready" ;;
            retireIdle)
                if [ "${MOCK_ACTIVE:-0}" = 1 ]; then echo false
                else rm "$HOME/ready"; echo true; fi ;;
            *) exit 1 ;;
        esac ;;
    -n)
        echo "preload:$CONFIGS_LOCK_PRELOAD" >> "$HOME/calls"
        echo "$TEST_REVISION" > "$HOME/ready" ;;
    -p)
        echo "cold:$CONFIGS_LOCK_PRELOAD" >> "$HOME/calls"
        exit "${MOCK_COLD_EXIT:-0}" ;;
    *) exit 1 ;;
esac
''')

    def mock(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def run_script(self, *args):
        subprocess.run(["bash", str(SCRIPT), *args], env=self.env, check=True, timeout=12)
        return self.log.read_text().splitlines()

    def test_warm_lock_confirms_secure_without_cold_start(self):
        self.ready.write_text(REVISION)
        self.assertEqual(self.run_script(), ["request", "secured"])

    def test_cold_lock_fallback_remains(self):
        self.assertEqual(self.run_script(), ["request", "cold:0"])

    def test_failed_cold_launch_recovers(self):
        self.env["MOCK_COLD_EXIT"] = "1"
        self.assertEqual(self.run_script(), ["request", "cold:0", "recovery"])

    def test_explicit_recovery_path(self):
        self.assertEqual(self.run_script("--fallback"), ["recovery"])

    def test_existing_hyprlock_not_replaced(self):
        self.env["MOCK_PGREP"] = "0"
        self.assertEqual(self.run_script(), [])

    def test_preload_does_not_lock_and_reuses_revision(self):
        self.assertEqual(self.run_script("--preload"), ["revision", "preload:1"])
        self.assertEqual(self.run_script("--preload"), ["revision", "preload:1", "revision"])

    def test_stale_idle_locker_replaced(self):
        self.ready.write_text("b" * 64)
        self.assertEqual(self.run_script("--preload"), ["revision", "retireIdle", "revision", "preload:1"])

    def test_stale_active_lock_not_retired_or_killed(self):
        self.ready.write_text("b" * 64)
        self.env["MOCK_ACTIVE"] = "1"
        self.assertEqual(self.run_script("--preload"), ["revision", "retireIdle"])
        self.assertTrue(self.ready.exists())

    def test_retire_refusal_keeps_locker(self):
        self.ready.write_text(REVISION)
        self.env["MOCK_ACTIVE"] = "1"
        self.assertEqual(self.run_script("--retire"), ["retireIdle"])
        self.assertTrue(self.ready.exists())

    def test_unconfirmed_lock_requests_recovery(self):
        self.ready.write_text(REVISION)
        self.env["MOCK_SECURED"] = "0"
        calls = self.run_script()
        self.assertEqual(calls[0], "request")
        self.assertEqual(calls[-1], "recovery")
        self.assertNotIn("cold:0", calls)

    def test_qml_lock_ipc_only_and_no_auto_reload(self):
        qml = (ROOT / "linux/quickshell/lock-trial/shell.qml").read_text()
        self.assertIn("Quickshell.watchFiles = false", qml)
        self.assertIn("root.requested || lock.secure || pam.active", qml)
        self.assertIn("root.securedSerial = root.requestSerial", qml)
        self.assertIn("locked: root.requested", qml)
        self.assertEqual(qml.count("root.requested = false"), 1)
        self.assertIn("if (result === PamResult.Success)", qml)
        self.assertNotIn("function unlock(", qml)


if __name__ == "__main__":
    unittest.main()
