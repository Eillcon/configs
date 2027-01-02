"""Qt compatibility resolution; no package transactions or external builds."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import quickshell_compat as q

OK = q.Probe("compatible", "matches")
BAD = q.Probe("mismatch", "Qt mismatch")
UNKNOWN = q.Probe("unknown", "unsupported option")


class CompatibilityTests(unittest.TestCase):
    def test_upstream_cli_result(self):
        for code, output, state in (
            (0, "", "compatible"),
            (1, "COMPATIBILITY WARNING: Quickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1", "mismatch"),
            (127, "quickshell: symbol lookup error: undefined symbol, version Qt_6_PRIVATE_API", "mismatch"),
            (1, "The following argument was not expected: --private-check-compat", "unknown"),
        ):
            with self.subTest(state=state), patch.object(q, "query", return_value=subprocess.CompletedProcess([], code, output, "")) as query:
                self.assertEqual(q.probe().state, state)
                query.assert_called_once_with("/usr/bin/quickshell", "--private-check-compat")

    def test_noop_compatible(self):
        with patch.object(q, "probe", return_value=OK), patch.object(q, "run") as run, patch.object(q, "confirm") as confirm:
            self.assertFalse(q.reconcile(repair=True))
            run.assert_not_called()
            confirm.assert_not_called()

    def test_check_only_and_unknown_never_mutate(self):
        for result, repair in ((BAD, False), (UNKNOWN, True)):
            with patch.object(q, "probe", return_value=result), patch.object(q, "run") as run, self.assertRaises(ValueError):
                q.reconcile(repair=repair)
            run.assert_not_called()

    def test_repository_preferred_then_build_if_rejected(self):
        for success in (True, False):
            with patch.object(q, "probe", return_value=BAD), patch.object(q.os, "geteuid", return_value=1000), patch.object(q.platform, "freedesktop_os_release", return_value={"ID": "cachyos"}), patch.object(q, "installed_version", return_value="0.3.2-1.1"), patch.object(q, "package_guard"), patch.object(q, "repo_candidates", return_value=[("cachyos/quickshell", "0.3.2-1.1")]), patch.object(q, "confirm", return_value=True), patch.object(q, "try_repository", return_value=success) as repo, patch.object(q, "repo_version", return_value="0.3.2-1"), patch.object(q, "at_least_release", return_value=True), patch.object(q, "rebuild") as build:
                self.assertTrue(q.reconcile(repair=True))
                repo.assert_called_once_with("cachyos/quickshell", "0.3.2-1.1")
                if success:
                    build.assert_not_called()
                else:
                    build.assert_called_once_with("0.3.2-1")

    def test_declined_repair_leaves_existing_binary(self):
        with patch.object(q, "probe", return_value=BAD), patch.object(q.os, "geteuid", return_value=1000), patch.object(q.platform, "freedesktop_os_release", return_value={"ID": "cachyos"}), patch.object(q, "installed_version", return_value="0.3.2-1"), patch.object(q, "package_guard"), patch.object(q, "repo_candidates", return_value=[("extra/quickshell", "0.3.2-1")]), patch.object(q, "confirm", return_value=False), patch.object(q, "try_repository") as repo, patch.object(q, "rebuild") as build, self.assertRaisesRegex(ValueError, "declined"):
            q.reconcile(repair=True)
        repo.assert_not_called()
        build.assert_not_called()

    def test_pending_updates_prevent_package_writes(self):
        with patch.object(q.Path, "exists", return_value=False), patch.object(q, "query", return_value=subprocess.CompletedProcess([], 0, "qt6-base 6.12.0 -> 6.12.1\n", "")), self.assertRaisesRegex(ValueError, "Pending OS updates"):
            q.package_guard()

    def test_incompatible_repository_archive_never_installed(self):
        with patch.object(q, "run") as run, patch.object(q, "query", return_value=subprocess.CompletedProcess([], 0, "/var/cache/pacman/pkg/\n", "")), patch.object(q, "package_archive", return_value=Path("/var/cache/pacman/pkg/quickshell.pkg.tar.zst")), patch.object(q, "archive_probe", return_value=BAD), patch.object(q, "verify") as verify:
            self.assertFalse(q.try_repository("extra/quickshell", "0.3.2-1"))
        run.assert_called_once_with("sudo", "pacman", "-Sw", "--", "extra/quickshell")
        verify.assert_not_called()

    def test_compatible_repository_archive_install_and_recheck(self):
        with patch.object(q, "run") as run, patch.object(q, "query", return_value=subprocess.CompletedProcess([], 0, "/var/cache/pacman/pkg/\n", "")), patch.object(q, "package_archive", return_value=Path("/var/cache/pacman/pkg/quickshell.pkg.tar.zst")), patch.object(q, "archive_probe", return_value=OK), patch.object(q, "package_guard"), patch.object(q, "repo_version", return_value="0.3.2-1"), patch.object(q, "verify") as verify:
            self.assertTrue(q.try_repository("extra/quickshell", "0.3.2-1"))
        self.assertEqual(run.call_args_list[-1].args, ("sudo", "pacman", "-S", "--", "extra/quickshell"))
        verify.assert_called_once()

    def test_build_only_stable_recipe_and_reject_bad_package(self):
        def command(*args, **kwargs):
            if args[0] == "git":
                source = Path(args[-1])
                source.mkdir()
                (source / ".SRCINFO").write_text("pkgbase = quickshell\n pkgver = 0.3.2\n pkgrel = 1\npkgname = quickshell\n")
            if args[0] == "makepkg":
                self.assertNotIn("--install", args)
        with patch.object(q, "run", side_effect=command) as run, patch.object(q, "confirm", return_value=True), patch.object(q, "query", return_value=subprocess.CompletedProcess([], 0, "", "")), patch.object(q, "package_guard"), patch.object(q, "package_archive", return_value=Path("/tmp/build.pkg.tar.zst")), patch.object(q, "archive_probe", return_value=BAD), self.assertRaisesRegex(ValueError, "failed Qt probe"):
            q.rebuild("0.3.2-1")
        self.assertTrue(any("--branch" in call.args and "0.3.2-1" in call.args for call in run.call_args_list))
        self.assertFalse(any("-U" in call.args for call in run.call_args_list))

if __name__ == "__main__":
    unittest.main()
