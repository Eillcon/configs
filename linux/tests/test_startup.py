"""Startup visual and process-policy checks (no live Wayland compositor)."""
import copy
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux"))
from appearance.generate import component, resolve_appearance
from appearance.live_preview import lua_config


class StartupTests(unittest.TestCase):
    def test_theme_background_matches_live_adapter(self):
        original = resolve_appearance(ROOT)
        modified = copy.deepcopy(original)
        modified["components"]["hyprland"] = copy.deepcopy(component(modified, "hyprland"))
        modified["components"]["hyprland"]["colors"]["background"] = "#123456"
        self.assertIn('background_color="rgba(123456ff)"', lua_config(modified, original))
        restored = component(original, "hyprland")["colors"]["background"][1:]
        self.assertIn(f'background_color="rgba({restored}ff)"', lua_config(original, modified))
        look = (ROOT / "linux/hyprland/look.lua").read_text()
        self.assertIn("background_color = rgba(a.background)", look)
        self.assertIn("disable_splash_rendering = true", look)

    def test_dock_entrance_policy(self):
        panel = (ROOT / "linux/quickshell/panel/Panel.qml").read_text()
        rules = (ROOT / "linux/hyprland/layerrules.lua").read_text()
        self.assertIn("layoutWidth: screen && screen.width > 0 ? screen.width : width", panel)
        self.assertNotIn("dockMotionReady", panel)
        self.assertIn("animateTransitions: false", panel)
        island = (ROOT / "linux/quickshell/island/Island.qml").read_text()
        self.assertIn("property bool animateTransitions: true", island)
        self.assertEqual(island.count("enabled: root.animateTransitions; NumberAnimation"), 4)
        for dimension in ("width", "height"):
            self.assertNotIn(f"Behavior on {dimension}", panel)
        self.assertIn('match = { namespace = "^personal-panel$" }, no_anim = true', rules)

    def test_immediate_overlay_opening(self):
        shell = (ROOT / "linux/quickshell/shell.qml").read_text()
        panel = (ROOT / "linux/quickshell/panel/Panel.qml").read_text()
        rules = (ROOT / "linux/hyprland/layerrules.lua").read_text()
        capture = (ROOT / "linux/quickshell/capture/CaptureOverlay.qml").read_text()
        self.assertIn("readonly property real revealProgress: 1", shell)
        self.assertNotIn("id:openAnimation", shell)
        self.assertIn("sourceSize.width: Math.ceil(carousel.width * 0.32 * 2)", shell)
        self.assertIn("asynchronous: true", shell[shell.index('source: "file://" + picker.path'):])
        self.assertNotIn("Behavior on width", panel)
        self.assertNotIn("Behavior on height", panel)
        self.assertIn('namespace = "^(personal-surface|impasto-capture)$"', rules)
        # Keep the actual frozen screenshot available before selection; no early overlay.
        self.assertIn("asynchronous: false", capture)
        self.assertIn("root.capture.active && root.photo !== null", capture)

    def test_fresh_start_and_revision_replacement(self):
        for replacing in (False, True):
            with self.subTest(replacing=replacing), tempfile.TemporaryDirectory() as directory:
                home = Path(directory)
                runtime = home / "runtime"
                runtime.mkdir()
                bin_dir = home / "bin"
                bin_dir.mkdir()
                config = home / ".config/quickshell/personal"
                (config / "core").mkdir(parents=True)
                fresh, old = "a" * 64, "b" * 64
                (config / "core/Settings.qml").write_text(f'    readonly property string revision: "{fresh}"\n')
                (config / "lock.sh").write_text('echo retire >> "$HOME/calls"\n')
                if replacing:
                    (home / "ready").write_text(old)
                qs = bin_dir / "qs"
                qs.write_text('''#!/bin/sh
case "$1" in
    ipc) [ -f "$HOME/ready" ] || exit 1
         printf '{"revision":"%s"}\\n' "$(cat "$HOME/ready")" ;;
    --private-check-compat) [ "${QS_MISMATCH:-}" != 1 ] ;;
    kill) echo kill >> "$HOME/calls"; rm -f "$HOME/ready" ;;
    -n) echo start >> "$HOME/calls"; echo "$NEW_REV" > "$HOME/ready" ;;
    *) exit 1 ;;
esac
''')
                qs.chmod(0o755)
                env = {**os.environ, "HOME": str(home), "XDG_RUNTIME_DIR": str(runtime),
                       "WAYLAND_DISPLAY": "wayland-test", "CONFIGS_SHELL_TEST": "0",
                       "NEW_REV": fresh, "PATH": str(bin_dir) + os.pathsep + os.environ["PATH"]}
                script = ROOT / "linux/quickshell/session.sh"
                if replacing:
                    failed = subprocess.run(["bash", str(script), "start"], env={**env, "QS_MISMATCH": "1"}, timeout=15)
                    self.assertNotEqual(failed.returncode, 0)
                    self.assertFalse((home / "calls").exists())
                    self.assertEqual((home / "ready").read_text(), old)
                subprocess.run(["bash", str(script), "start"], check=True, env=env, timeout=15)
                calls = (home / "calls").read_text().splitlines()
                self.assertEqual(calls, ["kill", "retire", "start"] if replacing else ["start"])
                subprocess.run(["bash", str(script), "start"], check=True, env=env, timeout=15)
                self.assertEqual((home / "calls").read_text().splitlines(), calls)


if __name__ == "__main__":
    unittest.main()
