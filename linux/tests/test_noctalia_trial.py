"""Static tests for isolated Noctalia v5 preview generation."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[2]

@unittest.skipUnless(shutil.which("magick"), "ImageMagick required by theme resolver")
class NoctaliaTrialTests(unittest.TestCase):
    def test_all_saved_themes_render_without_enabling_other_owners(self):
        for name in ("f40", "iss", "pantheon"):
            with self.subTest(theme=name), tempfile.TemporaryDirectory() as td:
                path = Path(td) / "noctalia"
                cmd = [sys.executable, str(ROOT / "linux/noctalia/render.py"),
                       "--theme", name, "--output", str(path)]
                subprocess.run(cmd, check=True, capture_output=True)
                config = tomllib.loads((path / "config.toml").read_text())
                palette = json.loads((path / "palettes/personal.json").read_text())
                original = json.loads((ROOT / f"linux/appearance/themes/{name}.json").read_text())
                self.assertEqual(palette["dark"]["primary"], original["colors"]["accent"])
                self.assertFalse(config["wallpaper"]["enabled"])
                self.assertFalse(config["lockscreen"]["enabled"])
                self.assertFalse(config["shell"]["polkit_agent"])
                self.assertFalse(config["shell"]["clipboard_enabled"])
                self.assertFalse(config["theme"]["templates"]["enable_builtin_templates"])
                self.assertEqual(config["plugins"]["auto_update"], "none")
                self.assertNotEqual(subprocess.run(cmd, capture_output=True).returncode, 0)

    def test_fresh_preview_owns_wallpaper_without_installing_old_shell(self):
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "noctalia"
            subprocess.run([sys.executable, str(ROOT / "linux/noctalia/render.py"),
                            "--fresh", "--connector", "Virtual-1", "--theme", "iss", "--output", str(out)],
                           check=True, capture_output=True)
            config = tomllib.loads((out / "config.toml").read_text())
            self.assertTrue(config["wallpaper"]["enabled"])
            self.assertTrue(Path(config["wallpaper"]["default"]["path"]).is_file())
            self.assertTrue(config["wallpaper"]["default"]["path"].endswith("iss.webp"))
            wm = tomllib.loads((out / "umbriel.toml").read_text())
            self.assertIn("noctalia", wm["general"]["autostart"])
            self.assertEqual(wm["layout"]["mode"], "dwindle")
            self.assertEqual(wm["output"]["Virtual-1"]["workspaces"], [str(i) for i in range(1, 11)])
            keys = {k: v["action"] for k, v in wm["keybinds"].items()}
            self.assertEqual(keys["Mod"], "spawn noctalia msg panel-toggle launcher")
            self.assertEqual(keys["Super+Shift+E"], "session-quit")
            self.assertEqual(keys["Super+Shift+Tab"], "workspace-set-layout toggle dwindle master scrolling stacking")
            for i in range(1, 11):
                k = i % 10
                self.assertEqual(keys[f"Super+{k}"], f"workspace-switch {i}")
                self.assertEqual(keys[f"Alt+{k}"], f"window-move-to-workspace {i}")
                self.assertEqual(keys[f"Alt+Shift+{k}"], f"window-move-to-workspace-silent {i}")
            self.assertIn("[colors-dark]", (out / "foot.ini").read_text())
            self.assertFalse(wm["animation"]["layers"]["enabled"])
            self.assertFalse((out / "hyprland.lua").exists())
            packages = tomllib.loads((ROOT / "linux/packages.toml").read_text())
            trial = packages["arch"]["trials"]["noctalia"]
            self.assertIn("noctalia", trial["native"])
            self.assertNotIn("quickshell", trial["native"])
            self.assertIn("umbriel", trial["native"])
            self.assertIn("xdg-desktop-portal-umbriel", trial["native"])
            self.assertNotIn("hyprland", trial["native"])
            self.assertNotIn("xdg-desktop-portal-hyprland", trial["native"])
            self.assertFalse(trial["aur"])

    @unittest.skipIf(os.getuid() == 0, "Fresh launcher intentionally rejects root")
    def test_fresh_installer_and_launch_guard(self):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            bin_dir = tmp / "bin"
            bin_dir.mkdir()
            runtime = tmp / "runtime"
            runtime.mkdir()
            log = tmp / "commands"
            def stub(name, script):
                path = bin_dir / name
                path.write_text("#!/bin/sh\n" + script + "\n")
                path.chmod(0o755)
            stub("pacman", "exit 99")
            stub("sudo", 'echo "$*" >> "$TEST_LOG"')
            for name in ("foot", "zsh", "yazi"):
                stub(name, "exit 99")
            stub("pgrep", "exit 1")
            stub("noctalia", """
if [ "$1" = --version ]; then echo 'noctalia 5.8.0'; exit; fi
echo "noctalia $*" >> "$TEST_LOG"
test -f "$3/config.toml"
""")
            stub("umbriel", """
if [ "$1" = --version ]; then echo "umbriel ${TEST_WM_VERSION:-1.1.0}"; exit; fi
if [ "$1" = -c ]; then
  echo "umbriel-launch $*" >> "$TEST_LOG"
  test -f "$2" && test -f "$NOCTALIA_CONFIG_HOME/noctalia/foot.ini"
  exit
fi
echo "umbriel $*" >> "$TEST_LOG"
test "$1 $2 $3" = 'config validate -c' && test -f "$4" && test -z "${TEST_REJECT:-}"
""")
            # Simulate the upstream managed launcher dropping CLI arguments.
            stub("start-umbriel", 'echo "unexpected wrapper launch" >> "$TEST_LOG"; exit 99')
            env = {**os.environ, "PATH": str(bin_dir) + ":" + os.environ["PATH"],
                   "XDG_RUNTIME_DIR": str(runtime), "UMBRIEL_OUTPUT": "Virtual-1", "TEST_LOG": str(log)}
            for k in ("WAYLAND_DISPLAY", "DISPLAY", "UMBRIEL_SOCKET", "HYPRLAND_INSTANCE_SIGNATURE"):
                env.pop(k, None)
            cmd = ["bash", str(ROOT / "linux/noctalia/fresh.sh")]
            subprocess.run(cmd + ["--install"], check=True, env=env, capture_output=True)
            self.assertIn("pacman -Syu --needed umbriel noctalia", log.read_text())
            self.assertNotIn("hyprland", log.read_text())
            log.unlink()
            subprocess.run(cmd + ["--theme", "f40"], check=True, env=env, capture_output=True)
            self.assertEqual([line.split()[0] for line in log.read_text().splitlines()],
                             ["noctalia", "umbriel", "umbriel-launch"])
            self.assertFalse(list(runtime.glob("configs-noctalia-fresh.*")))
            log.unlink()
            result = subprocess.run(cmd, env={**env, "TEST_REJECT": "1"}, capture_output=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn("umbriel-launch", log.read_text())
            self.assertFalse(list(runtime.glob("configs-noctalia-fresh.*")))
            log.unlink()
            result = subprocess.run(cmd, env={**env, "TEST_WM_VERSION": "2.0.0"}, capture_output=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(log.exists())

    def test_umbriel_appearance_inheritance(self):
        sys.path.insert(0, str(ROOT / "linux/appearance"))
        sys.path.insert(0, str(ROOT / "linux"))
        from generate import resolve_appearance
        from umbriel.render import render_umbriel, foot_config
        for theme in ("f40", "iss", "pantheon"):
            for mode in ("fixed", "wallpaper"):
                with self.subTest(theme=theme, mode=mode):
                    profile = resolve_appearance(ROOT, theme, mode)
                    wm = tomllib.loads(render_umbriel(profile, "Virtual-1", Path("/tmp/trial space")))
                    self.assertEqual(wm["colors"]["border"]["focused"], profile["colors"]["accent"])
                    self.assertEqual(wm["appearance"]["corner_radius"], profile["style"]["windowRadius"])
                    self.assertIn("foot -c '/tmp/trial space/foot.ini'", wm["general"]["autostart"][1])
                    self.assertIn(profile["colors"]["accent"][1:], foot_config(profile))
        profile["components"]["umbriel"] = {
            "variant": "default", "style": {**profile["style"], "windowRadius": 18,
                "blurEnabled": False, "animationMs": 0}, "colors": profile["colors"]}
        wm = tomllib.loads(render_umbriel(profile, "Virtual-1", Path("/tmp/trial")))
        self.assertEqual(wm["appearance"]["corner_radius"], 18)
        self.assertFalse(wm["appearance"]["blur"]["enabled"])
        self.assertFalse(wm["animation"]["enabled"])
        self.assertIn("blur=no", foot_config(profile))


if __name__ == "__main__":
    unittest.main()
