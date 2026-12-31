"""Mocked lock helper lifecycle tests; never acquire a real session lock."""
import fcntl
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "linux/quickshell/lock.sh"


class LockHelperTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.runtime = self.home / "runtime"
        self.runtime.mkdir()
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.config = self.home / ".config/quickshell/personal/lock-trial.qml"
        self.config.parent.mkdir(parents=True)
        self.config.touch()
        self.log = self.home / "calls"
        self.log.touch()
        self.env = {**os.environ, "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.runtime),
                    "WAYLAND_DISPLAY": "wayland-test", "PATH": str(self.bin) + os.pathsep + os.environ["PATH"]}
        self.mock("pgrep", 'exit "${MOCK_PGREP:-1}"')
        self.mock("hyprlock", 'echo recovery >> "$HOME/calls"')
        self.mock("qs", r'''
case "$1" in
    ipc)
        [ "$5" = locker ] && [ "$6" = retireIdle ] && [ "$7" = wayland-test ] || exit 1
        echo retireIdle >> "$HOME/calls"
        echo "${MOCK_RETIRE:-false}"
        ;;
    -p)
        echo cold >> "$HOME/calls"
        exit "${MOCK_COLD_EXIT:-0}" ;;
    *) echo unexpected >> "$HOME/calls"; exit 1 ;;
esac
''')

    def mock(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def run_script(self, *args, expected=0):
        result = subprocess.run(["bash", str(SCRIPT), *args], env=self.env, timeout=12)
        self.assertEqual(result.returncode, expected)
        return self.log.read_text().splitlines()

    def test_cold_lock_no_ipc_or_resident_launch(self):
        self.assertEqual(self.run_script(), ["cold"])

    def test_failed_cold_launch_recovers(self):
        self.env["MOCK_COLD_EXIT"] = "1"
        self.assertEqual(self.run_script(), ["cold", "recovery"])

    def test_missing_config_recovers(self):
        self.config.unlink()
        self.assertEqual(self.run_script(), ["recovery"])

    def test_explicit_recovery_path(self):
        self.assertEqual(self.run_script("--fallback"), ["recovery"])

    def test_existing_hyprlock_not_replaced(self):
        self.env["MOCK_PGREP"] = "0"
        self.assertEqual(self.run_script(), [])

    def test_duplicate_lock_request_is_ignored(self):
        with (self.runtime / "personal-lock-wayland-test.guard").open("w") as guard:
            fcntl.flock(guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
            self.assertEqual(self.run_script(), [])

    def test_preload_is_rejected(self):
        self.assertEqual(self.run_script("--preload", expected=2), [])

    def test_legacy_retirement_is_guarded_by_old_ipc(self):
        self.assertEqual(self.run_script("--retire"), ["retireIdle"])

    def test_qml_only_pam_success_releases_lock(self):
        qml = (ROOT / "linux/quickshell/lock-trial/shell.qml").read_text()
        self.assertIn("Quickshell.watchFiles = false", qml)
        self.assertIn("property bool requested: true", qml)
        self.assertIn("locked: root.requested", qml)
        self.assertEqual(qml.count("root.requested = false"), 1)
        self.assertIn("if (result === PamResult.Success)", qml)
        self.assertIn("Qt.quit()", qml)
        self.assertNotIn("IpcHandler", qml)
        self.assertNotIn("CONFIGS_LOCK_PRELOAD", qml)
        self.assertIn("asynchronous: true", qml)

    def test_session_helper_does_not_preload(self):
        session = (ROOT / "linux/quickshell/session.sh").read_text()
        self.assertNotIn("--preload", session)
        self.assertNotIn("preload_locker", session)


if __name__ == "__main__":
    unittest.main()
