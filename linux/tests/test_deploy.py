"""Stage 2 unit/fault injection plus optional genuine Chezmoi integration."""
import importlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch
from contextlib import contextmanager

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import deploy
import targets
import resolve

REAL_WHICH = shutil.which

def with_chezmoi(name, *args, **kwargs):
    return "chezmoi" if name == "chezmoi" else REAL_WHICH(name, *args, **kwargs)

M = ".config/mise/config.toml"
Y = ".config/yazi/yazi.toml"
K = ".config/yazi/keymap.toml"
STAGE5 = {".config/hypr/" + n for n in ("env.lua", "look.lua", "animations.lua", "layouts.lua", "workspaces.lua", "windowrules.lua", "layerrules.lua", "input.lua", "keybinds.lua", "hyprland.lua", "hypridle.conf", "hyprlock.conf", "xdph.conf", "monitors.lua", "appearance.lua", "programs.lua", "shortcuts.lua", "desktop.lua")} | {".config/personal-desktop/shortcuts.json"}
STAGE6 = {".config/hypr/wallpaper.lua", ".config/personal-desktop/appearance/active.json",
          ".config/personal-desktop/appearance/wallpaper.sh", ".config/yazi/theme.toml",
          ".config/zed/themes/personal-desktop.json"} | {f".local/share/wallpapers/{n}.webp" for n in ("f40","iss","pantheon")}
STAGE7 = {".config/hypr/shell.lua", ".config/quickshell/personal/core/Settings.qml",
          ".config/quickshell/personal/shell.qml", ".config/quickshell/personal/session.sh",
          ".config/quickshell/personal/core/qmldir"} | {
          ".config/quickshell/personal/core/" + n + ".qml" for n in ("Commands","Icons","Motion","Style","Theme")} | {
          ".config/quickshell/personal/components/" + n + ".qml" for n in (
          "Button","Card","CoverArt","DesktopText","Divider","Graph","Heading","Icon","IconButton","Input",
          "LayerSurface","ListRow","IslandBackground","PasswordBackdrop","NotchShape","Pill","Popup","Preview","Progress","Ring","ScrollArea",
          "SettingGroup","SettingRow","Slider","Spectrum","Surface","Tabs","Toggle")}
STAGE8 = {".config/quickshell/personal/scripts/icon-theme.py", ".config/quickshell/personal/components/ThemeTooltip.qml", ".config/quickshell/personal/panel/Panel.qml", ".config/quickshell/personal/island/Island.qml",
          ".config/quickshell/personal/notifications/Popup.qml",
          ".config/quickshell/personal/notifications/Service.qml"} | {".config/quickshell/personal/" + n for n in ("lock.sh", "lock-trial.qml", "capture/Service.qml", "capture/CaptureBar.qml", "capture/CaptureOverlay.qml", "scripts/capture.py", "scripts/cava.conf", "calculator/Plot.qml", "calculator/calculate.py", "settings/SettingsView.qml", "settings/AppearanceEditor.qml", "settings/AppearanceService.qml", "settings/SettingsSafety.js", "settings/SettingField.qml", "settings/ChoicePicker.qml", "settings/ColourPicker.qml", "settings/DesktopEditor.qml", "settings/DesktopService.qml", "settings/ShortcutField.qml", "settings/ThemeManager.qml", "settings/AudioSettings.qml")}
STAGE4 = {".config/zsh/copy-last.zsh", ".local/bin/cl-copy", ".zshrc", ".config/zsh/aliases.zsh", ".config/foot/foot.ini", ".config/starship.toml", ".config/starship/modules.toml", ".config/starship/powerline.py"}


def simulated_runner(home, selected, action, executable):
    """Test double for transaction logic only; not evidence of Chezmoi operation."""
    if action == "apply":
        for target, (_, content) in selected.items():
            p = home / target
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(content)
    elif action == "verify":
        for target, (_, content) in selected.items():
            if (home / target).read_bytes() != content:
                raise ValueError("not verified")


class UnitTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for folder in ("linux", "apps", "hardware"):
            shutil.copytree(ROOT / folder, self.root / folder)
        self.state = self.home / deploy.STATE_DIR

    def apply(self, profile="vm", action="apply", replace=False, runner=simulated_runner):
        return deploy.execute(self.home, profile, action, replace, self.root, runner)

    def test_selected_targets(self):
        t, deferred = targets.collect(self.root, resolve.resolve(self.root, "vm"))
        self.assertEqual(set(t), {M,Y,K} | STAGE4 | STAGE5 | STAGE6 | STAGE7 | STAGE8)
        self.assertNotIn("foot", deferred)
        self.assertNotIn("steam", deferred)

    def test_excluded_app_targets(self):
        p = self.root / "hardware/vm/profile.toml"
        p.write_text(p.read_text().replace('"gamemode"]', '"gamemode", "mise"]'))
        t, _ = targets.collect(self.root, resolve.resolve(self.root, "vm"))
        self.assertEqual(set(t), {Y,K} | STAGE4 | STAGE5 | STAGE6 | STAGE7 | STAGE8)

    def test_added_module_target_automatically_discovered(self):
        p = self.root / "apps/brave"
        (p / "prefs.json").write_text("{}\n")
        (p / "deploy.toml").write_text('[files]\n"prefs.json" = ".config/brave/prefs.json"\n')
        t, _ = targets.collect(self.root, resolve.resolve(self.root, "vm"))
        self.assertIn(".config/brave/prefs.json", t)

    def test_duplicate_target(self):
        p = self.root / "apps/brave"
        (p / "prefs").write_text("x")
        (p / "deploy.toml").write_text(f'[files]\n"prefs" = "{M}"\n')
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            targets.collect(self.root, resolve.resolve(self.root, "vm"))

    def test_path_traversal_and_chezmoi_attributes(self):
        for bad in ("/etc/passwd", ".config/../secret", ".config/run_script",
                    ".config/exact_dir/x", ".config/x.tmpl", ".config/x.age",
                    ".local/state/x", ".config/chezmoi/config.json"):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                targets.target_parts(bad)
        with self.assertRaises(ValueError):
            targets.regular_source(self.root / "apps/mise", "../zsh")

    def test_empty_source(self):
        (self.root / "apps/mise/config.toml").write_text(" ")
        with self.assertRaisesRegex(ValueError, "Empty"):
            targets.collect(self.root, resolve.resolve(self.root, "vm"))

    def test_symlink_source(self):
        p = self.root / "apps/mise/config.toml"
        p.unlink()
        p.symlink_to("/etc/passwd")
        with self.assertRaisesRegex(ValueError, "Symlink"):
            targets.collect(self.root, resolve.resolve(self.root, "vm"))

    def test_symlink_destination(self):
        p = self.home / ".config"
        p.symlink_to(self.root, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, "Symlink"):
            self.apply()

    def test_hardlink_destination(self):
        p = self.home / M
        p.parent.mkdir(parents=True)
        p.write_text("existing")
        os.link(p, self.home / "hardlink")
        with self.assertRaisesRegex(ValueError, "regular file"):
            self.apply()

    def test_dry_run_no_destination_writes(self):
        self.apply(action="diff")
        self.assertEqual(list(self.home.iterdir()), [])

    def test_repeat_apply_and_saved_profile(self):
        self.apply()
        first = (self.state / "state.json").read_bytes()
        self.apply(profile=None)
        self.assertEqual(first, (self.state / "state.json").read_bytes())
        self.apply(profile=None, action="verify")
        self.assertFalse((self.state / "pending.json").exists())

    def test_preserve_unrelated_inactive_and_local_files(self):
        p = self.home / ".config/other/prefs"
        p.parent.mkdir(parents=True)
        p.write_text("unrelated")
        self.apply()
        (self.home / M).write_text("local")
        with self.assertRaisesRegex(ValueError, "locally modified"):
            self.apply()
        profile = self.root / "hardware/vm/profile.toml"
        profile.write_text(profile.read_text().replace('"gamemode"]', '"gamemode", "mise"]'))
        self.apply()
        self.assertEqual((self.home / M).read_text(), "local")
        self.assertEqual(p.read_text(), "unrelated")

    def test_approved_replacement(self):
        p = self.home / M
        p.parent.mkdir(parents=True)
        p.write_text("existing")
        with self.assertRaisesRegex(ValueError, "Existing"):
            self.apply()
        self.apply(replace=True)
        self.assertEqual(p.read_bytes(), (self.root / "apps/mise/config.toml").read_bytes())
        backups = list(self.state.glob("backup-*.json"))
        self.assertEqual(len(backups), 1)
        import base64
        self.assertEqual(base64.b64decode(json.loads(backups[0].read_text())["files"][M]["data"]), b"existing")

    def test_fault_rollback_preserves_bytes_permissions_and_state(self):
        self.apply()
        p = self.home / M
        p.write_text("locally changed")
        p.chmod(0o640)
        before = (self.state / "state.json").read_bytes()
        def failing(home, selected, action, executable):
            p.write_text("wrong")
            p.chmod(0o600)
            raise RuntimeError("injected failure")
        with self.assertRaisesRegex(RuntimeError, "injected"):
            self.apply(replace=True, runner=failing)
        self.assertEqual(p.read_text(), "locally changed")
        self.assertEqual(p.stat().st_mode & 0o777, 0o640)
        self.assertEqual((self.state / "state.json").read_bytes(), before)
        self.assertFalse((self.state / "pending.json").exists())

    def test_failure_removes_only_new_targets(self):
        def failing(home, selected, action, executable):
            simulated_runner(home, selected, action, executable)
            (home / ".config/yazi/unrelated").write_text("keep")
            raise RuntimeError("failed")
        with self.assertRaises(RuntimeError):
            self.apply(runner=failing)
        self.assertFalse((self.home / M).exists())
        self.assertFalse((self.home / Y).exists())
        self.assertEqual((self.home / ".config/yazi/unrelated").read_text(), "keep")
        self.assertFalse((self.state / "state.json").exists())

    def test_interrupted_recovery(self):
        self.apply()
        saved = deploy.read_json(self.state / "state.json")
        t, _ = targets.collect(self.root, resolve.resolve(self.root, "vm"))
        deploy.atomic_json(self.state / "pending.json", deploy.snapshot(self.home, t, saved))
        (self.home / M).write_text("partial update")
        with self.assertRaisesRegex(ValueError, "Interrupted"):
            self.apply()
        self.apply(profile=None, action="recover")
        self.assertEqual((self.home / M).read_bytes(), t[M][1])

    def test_concurrent_lock(self):
        self.state.mkdir(mode=0o700)
        with deploy.lock(self.state):
            with self.assertRaises(BlockingIOError):
                self.apply()

    def test_sddm_hook_after_commit_and_source_context_only(self):
        events = []
        @contextmanager
        def edit():
            events.append("source-start")
            yield
            events.append("source-committed")
        def sync(root, home, directory, *, provision):
            self.assertEqual(events, ["source-start", "source-committed"])
            self.assertFalse((directory / "pending.json").exists())
            self.assertEqual(deploy.read_json(directory / "state.json")["theme"], "iss")
            self.assertTrue(provision)
            events.append("sddm")
        with patch.object(deploy.Path, "home", return_value=self.home), \
                patch.object(deploy, "run_chezmoi", simulated_runner), \
                patch.object(deploy.shutil, "which", side_effect=with_chezmoi), \
                patch.object(deploy, "sddm_selected", return_value=True), \
                patch.object(deploy, "sync_login_theme", side_effect=sync) as hook:
            deploy.execute(self.home, "vm", "apply", root=self.root, runner=simulated_runner,
                           theme="iss", source_edit=edit(), provision_sddm=True)
            self.assertEqual(events[-1], "sddm")
            self.assertEqual(hook.call_count, 1)
            for action in ("diff", "verify"):
                deploy.execute(self.home, "vm", action, root=self.root, runner=simulated_runner)
            self.assertEqual(hook.call_count, 1)

    def test_sddm_hook_never_runs_for_tests_or_failed_deployments(self):
        def failing(*args):
            raise ValueError("injected failure")
        with patch.object(deploy, "sync_login_theme") as hook:
            self.apply()
            hook.assert_not_called()
            with patch.object(deploy.Path, "home", return_value=self.home), \
                    patch.object(deploy, "run_chezmoi", failing), \
                    patch.object(deploy.shutil, "which", side_effect=with_chezmoi):
                with self.assertRaisesRegex(ValueError, "injected failure"):
                    deploy.execute(self.home, "vm", "apply", root=self.root, runner=failing)
            hook.assert_not_called()

    def test_other_display_manager_is_left_alone(self):
        with patch.object(deploy.Path, "home", return_value=self.home), \
                patch.object(deploy, "run_chezmoi", simulated_runner), \
                patch.object(deploy.shutil, "which", side_effect=with_chezmoi), \
                patch.object(deploy, "sddm_selected", return_value=False), \
                patch.object(deploy, "sync_login_theme") as hook:
            deploy.execute(self.home, "vm", "apply", root=self.root, runner=simulated_runner,
                           provision_sddm=True)
            hook.assert_not_called()

    def test_sddm_failure_preserves_committed_desktop_and_records_retry(self):
        import sddm_theme
        self.apply()
        before = (self.state / "state.json").read_bytes()
        with patch.object(sddm_theme, "sync_committed", side_effect=ValueError("helper unavailable")), \
                patch.dict(deploy.os.environ, {"WAYLAND_DISPLAY": ""}):
            deploy.sync_login_theme(self.root, self.home, self.state)
        self.assertEqual((self.state / "state.json").read_bytes(), before)
        error = self.state / "sddm-sync-error.txt"
        self.assertIn("helper unavailable", error.read_text())
        with patch.object(sddm_theme, "sync_committed"):
            deploy.sync_login_theme(self.root, self.home, self.state)
        self.assertFalse(error.exists())

    def test_real_home_refused(self):
        with self.assertRaises(ValueError):
            deploy.safe_home(Path.home())


@unittest.skipUnless(shutil.which("chezmoi") and shutil.which("Hyprland") and shutil.which("foot") and os.geteuid() != 0,
                     "Real Chezmoi, Hyprland and unprivileged user required")
class ChezmoiIntegration(unittest.TestCase):
    def test_disposable_home_end_to_end(self):
        with tempfile.TemporaryDirectory() as d:
            home = deploy.safe_home(d)
            deploy.execute(home, "vm", "diff")
            self.assertEqual(list(home.iterdir()), [])
            p = home / ".config/other"
            p.mkdir(parents=True)
            (p / "unrelated").write_text("keep")
            deploy.execute(home, "vm", "apply")
            deploy.execute(home, None, "verify")
            deploy.execute(home, None, "apply")
            self.assertEqual((home / M).read_bytes(), (ROOT / "apps/mise/config.toml").read_bytes())
            self.assertEqual((p / "unrelated").read_text(), "keep")
            (home / M).write_text("local")
            with self.assertRaises(ValueError):
                deploy.execute(home, None, "apply")
            deploy.execute(home, None, "apply", replace=True)
            deploy.execute(home, None, "verify")


if __name__ == "__main__":
    unittest.main()
