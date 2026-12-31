"""Stage 6 real image decoding, theme selection and mocked live refresh."""
import configparser
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from unittest.mock import patch

from test_deploy import ROOT, simulated_runner
from targets import collect
from resolve import resolve
import deploy
from appearance import editor
from appearance.generate import resolve_appearance, wallpapers, contrast, decode_image, MODES

ACTIVE = ".config/personal-desktop/appearance/active.json"


class AppearanceTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "repo"
        self.home = Path(temp.name) / "home"
        self.home.mkdir(mode=0o700)
        for name in ("linux","apps","hardware"):
            self.root.mkdir(exist_ok=True)
            shutil.copytree(ROOT / name, self.root / name)

    def targets(self, theme="f40", palette="fixed", wallpaper=None):
        return collect(self.root, resolve(self.root, "vm"), theme, palette, wallpaper)[0]

    def apply(self, action="apply", **options):
        deploy.execute(self.home, "vm", action, root=self.root, runner=simulated_runner, **options)

    def test_preset_inheritance_and_reset(self):
        folder = self.root / "linux/appearance"
        theme_path = folder / "themes/f40.json"
        original = json.loads(theme_path.read_text())
        baseline = resolve_appearance(self.root)
        theme_path.write_text(json.dumps(dict(original, preset="minimal")))
        self.assertEqual(resolve_appearance(self.root), baseline)
        preset_path = folder / "presets/custom.json"
        preset_path.write_text(json.dumps({"name": "Custom", "style": {"gapInner": 8, "windowRadius": 9},
            "components": {"foot": {"style": {"terminalFontSize": 14, "padding": 12}}}}))
        theme = dict(original, preset="custom", style={"windowRadius": 5},
                     components={"foot": {"style": {"padding": 3}}})
        theme_path.write_text(json.dumps(theme))
        a = resolve_appearance(self.root)
        self.assertEqual((a["style"]["gapInner"], a["style"]["windowRadius"]), (8, 5))
        self.assertEqual(a["components"]["foot"]["style"]["terminalFontSize"], 14)
        self.assertEqual(a["components"]["foot"]["style"]["padding"], 3)
        del theme["style"]["windowRadius"]
        del theme["components"]["foot"]["style"]["padding"]
        theme_path.write_text(json.dumps(theme))
        a = resolve_appearance(self.root)
        self.assertEqual(a["style"]["windowRadius"], 9)
        self.assertEqual(a["components"]["foot"]["style"]["padding"], 12)
        for invalid in ("missing", "../custom", None):
            theme_path.write_text(json.dumps(dict(theme, preset=invalid)))
            with self.assertRaises(ValueError):
                resolve_appearance(self.root)
        theme_path.write_text(json.dumps(theme))
        preset_path.write_text(json.dumps({"name": "Bad", "style": {"gapInner": -1}}))
        with self.assertRaises(ValueError):
            resolve_appearance(self.root)

    def test_theme_full_reset_preview_save_and_rollback(self):
        folder = self.root / "linux/appearance"
        theme = folder / "themes/f40.json"
        preset = folder / "presets/minimal.json"
        other = folder / "themes/iss.json"
        other2 = folder / "themes/pantheon.json"
        # A deliberately different preset and theme; include legacy component variant.
        preset.write_text(json.dumps({"name":"Minimal", "style":{"padding":7},
            "colors":{"accent":"#123456"}, "panel":{"spacing":8}, "wallpaper":"iss",
            "components":{"tooltip":{"variant":"plain","style":{"radius":12}}}}))
        source = {"name":"F40", "preset":"minimal", "style":{"padding":11},
                  "colors":{"accent":"#abcdef"}, "panel":{"spacing":12}, "wallpaper":"pantheon",
                  "components":{"tooltip":{"variant":"square","style":{"radius":4},
                                           "colors":{"text":"#123456"}}}}
        theme.write_text(json.dumps(source))
        self.apply()
        untouched = [p.read_bytes() for p in (preset,other,other2)]
        original = theme.read_bytes()
        def reset(group,key,component=""):
            return {"group":group,"key":key,"component":component,"value":None}
        changes = [reset("style","padding"), reset("colors","accent"), reset("panel","spacing"),
                   reset("wallpaper","wallpaper"), reset("style","radius","tooltip"),
                   reset("colors","text","tooltip"), reset("variant","variant","tooltip")]
        request = self.editor_request(changes)
        *_, candidate, preview = editor.prepare(self.root,self.home,request)
        self.assertEqual(candidate, {"name":"F40","preset":"minimal"})
        self.assertEqual(preview["style"]["padding"],7)
        self.assertEqual(preview["colors"]["accent"],"#123456")
        self.assertEqual(preview["panel"]["spacing"],8)
        self.assertEqual(preview["wallpaperId"],"iss")
        self.assertEqual(preview["components"]["tooltip"]["variant"],"plain")
        self.assertEqual(preview["components"]["tooltip"]["style"]["radius"],12)
        self.assertEqual(theme.read_bytes(),original)
        def fail(*args):
            simulated_runner(*args)
            raise RuntimeError("injected failure")
        with self.assertRaises(RuntimeError):
            editor.save(self.root,self.home,request,fail)
        self.assertEqual(theme.read_bytes(),original)
        result = editor.save(self.root,self.home,request,simulated_runner)
        self.assertEqual(json.loads(theme.read_text()),candidate)
        self.assertEqual(result["appearance"],preview)
        self.assertEqual(json.loads((self.home / ACTIVE).read_text()),preview)
        self.assertEqual([p.read_bytes() for p in (preset,other,other2)],untouched)
        # Future preset updates propagate, proving no values were copied.
        updated = json.loads(preset.read_text())
        updated["style"]["padding"] = 9
        preset.write_text(json.dumps(updated))
        self.assertEqual(resolve_appearance(self.root)["style"]["padding"],9)

    def test_reset_wallpaper_without_matching_asset(self):
        folder = self.root / "linux/appearance"
        path = folder / "themes/custom.json"
        source = {"name":"Custom","preset":"minimal","wallpaper":"iss"}
        path.write_text(json.dumps(source))
        candidate = editor.candidate(source,[{"group":"wallpaper","key":"wallpaper","component":"","value":None}])
        path.write_text(json.dumps(candidate))
        self.assertEqual(resolve_appearance(self.root,"custom")["wallpaperId"],"f40")
        from appearance.manager import inventory
        self.assertEqual(inventory(self.root)["themeDetails"]["custom"]["wallpaper"],"f40")
        with self.assertRaises(ValueError):
            resolve_appearance(self.root,"custom",theme_override=dict(candidate,wallpaper="missing"))

    def test_settings_component_overrides_are_theme_local(self):
        path = self.root / "linux/appearance/themes/f40.json"
        original = json.loads(path.read_text())
        original.setdefault("components", {})["settings"] = {"style": {"padding": 18, "backgroundOpacity": 0.9}}
        path.write_text(json.dumps(original))
        resolved = resolve_appearance(self.root, "f40")
        self.assertEqual(resolved["components"]["settings"]["style"]["padding"], 18)
        self.assertEqual(resolved["components"]["settings"]["style"]["backgroundOpacity"], 0.9)
        self.assertNotIn("settings", resolve_appearance(self.root, "iss")["components"])

    def editor_request(self, changes):
        state, _, _, sha = editor.session(self.root, self.home)
        return {"theme": state["theme"], "sha": sha, "changes": changes}

    def test_editor_preview_and_apply_preserve_inheritance(self):
        self.apply()
        path = self.root / "linux/appearance/themes/f40.json"
        before = path.read_bytes()
        original_style = json.loads(before).get("style", {})
        inherited = resolve_appearance(self.root, "f40", theme_override={k:v for k,v in json.loads(before).items() if k != "style"})["style"]["backgroundOpacity"]
        other = (self.root / "linux/appearance/themes/iss.json").read_bytes()
        req = self.editor_request([
            {"group":"style", "key":"backgroundOpacity", "component":"", "value":0.85},
            {"group":"style", "key":"radius", "component":"settings", "value":8},
            {"group":"panel", "key":"spacing", "component":"", "value":12},
        ])
        _, _, _, _, candidate, appearance = editor.prepare(self.root, self.home, req)
        self.assertEqual(appearance["panel"]["spacing"], 12)
        self.assertEqual(path.read_bytes(), before)
        result = editor.save(self.root, self.home, req, simulated_runner)
        self.assertEqual(result["appearance"]["style"]["backgroundOpacity"], 0.85)
        self.assertEqual(json.loads((self.home / ACTIVE).read_text())["components"]["settings"]["style"]["radius"], 8)
        self.assertEqual((self.root / "linux/appearance/themes/iss.json").read_bytes(), other)
        reset = self.editor_request([{"group":"style", "key":"backgroundOpacity", "component":"", "value":None}])
        result = editor.save(self.root, self.home, reset, simulated_runner)
        expected_style = {k:v for k,v in original_style.items() if k != "backgroundOpacity"}
        saved = json.loads(path.read_text())
        self.assertEqual(saved.get("style", {}), expected_style)
        if not expected_style:
            self.assertNotIn("style", saved)
        self.assertEqual(result["appearance"]["style"]["backgroundOpacity"], inherited)

    def test_editor_rejects_stale_and_invalid_edits(self):
        self.apply()
        path = self.root / "linux/appearance/themes/f40.json"
        before = path.read_bytes()
        for change in (
            {"group":"style", "key":"backgroundOpacity", "component":"", "value":"bad"},
            {"group":"colors", "key":"text", "component":"", "value":"not-a-colour"},
            {"group":"panel", "key":"spacing", "component":"", "value":999},
            {"group":"preset", "key":"preset", "component":"", "value":"../bad"},
        ):
            with self.assertRaises(ValueError):
                editor.save(self.root, self.home, self.editor_request([change]), simulated_runner)
            self.assertEqual(path.read_bytes(), before)
        req = self.editor_request([])
        req["sha"] = "bad"
        with self.assertRaises(ValueError):
            editor.save(self.root, self.home, req, simulated_runner)

    def test_editor_rolls_back_source_if_deployment_fails(self):
        self.apply()
        path = self.root / "linux/appearance/themes/f40.json"
        before = path.read_bytes()
        deployed = (self.home / ACTIVE).read_bytes()
        req = self.editor_request([{"group":"style", "key":"padding", "component":"", "value":9}])
        def fail(home, selected, action, executable):
            simulated_runner(home, selected, action, executable)
            raise ValueError("injected failure")
        with self.assertRaises(ValueError):
            editor.save(self.root, self.home, req, fail)
        self.assertEqual(path.read_bytes(), before)
        self.assertEqual((self.home / ACTIVE).read_bytes(), deployed)

    def test_default_hover_does_not_force_pill(self):
        for theme in ("f40", "iss", "pantheon"):
            resolved = resolve_appearance(self.root, theme)
            self.assertNotIn("hover", resolved["components"])

    def test_preset_palette_wallpaper_and_panel(self):
        folder = self.root / "linux/appearance"
        original = resolve_appearance(self.root, "iss")
        preset = {"name": "Custom", "colors": original["colors"], "wallpaper": "iss",
                  "panel": {"height": 30, "spacing": 12}}
        (folder / "presets/custom.json").write_text(json.dumps(preset))
        path = folder / "themes/custom.json"
        theme = {"name": "Custom", "preset": "custom", "panel": {"spacing": 9}}
        path.write_text(json.dumps(theme))
        a = resolve_appearance(self.root, "custom")
        self.assertEqual(a["colors"], original["colors"])
        self.assertEqual(a["wallpaperId"], "iss")
        self.assertEqual((a["panel"]["height"], a["panel"]["spacing"]), (30, 9))
        generated = self.targets("custom")[".config/quickshell/personal/core/Settings.qml"][1]
        self.assertIn(b'"height": 30', generated)
        self.assertEqual(resolve_appearance(self.root, "custom", wallpaper="f40")["wallpaperId"], "f40")
        del theme["panel"]["spacing"]
        path.write_text(json.dumps(theme))
        self.assertEqual(resolve_appearance(self.root, "custom")["panel"]["spacing"], 12)
        theme["panel"]["height"] = 0
        path.write_text(json.dumps(theme))
        with self.assertRaises(ValueError):
            resolve_appearance(self.root, "custom")

    def test_fixed_and_wallpaper_palettes(self):
        for name in ("f40","iss","pantheon"):
            fixed = resolve_appearance(ROOT, name)
            for mode in MODES:
                with self.subTest(theme=name, mode=mode):
                    a = resolve_appearance(ROOT, name, mode)
                    self.assertEqual(a, resolve_appearance(ROOT, name, mode))
                    if mode == "wallpaper":
                        self.assertNotEqual(a["colors"], fixed["colors"])
                    c = a["colors"]
                    self.assertGreaterEqual(contrast(c["text"], c["surfaceHover"]), 4.5)
                    self.assertGreaterEqual(contrast(c["accentText"], c["accent"]), 4.5)

    def test_actual_adapters_for_each_theme(self):
        for name in ("f40","iss","pantheon"):
            t = self.targets(name)
            a = json.loads(t[ACTIVE][1])
            c = a["colors"]
            ini = configparser.ConfigParser()
            ini.read_string(t[".config/foot/foot.ini"][1].decode())
            self.assertEqual(ini["colors-dark"]["background"], c["background"][1:])
            self.assertEqual(ini["colors-dark"]["alpha"], str(a["style"]["backgroundOpacity"]))
            self.assertEqual(ini["colors-dark"]["blur"], "yes")
            self.assertEqual(tomllib.loads(t[".config/yazi/theme.toml"][1].decode())["mgr"]["cwd"]["fg"], "cyan")
            self.assertEqual(json.loads(t[".config/zed/themes/personal-desktop.json"][1])["themes"][0]["style"]["text.accent"], c["accent"])
            self.assertIn(c["accent"].encode(), t[".config/hypr/appearance.lua"][1])
            for name, data in wallpapers(self.root).items():
                self.assertEqual(t[f".local/share/wallpapers/{name}.webp"][1], data)

    def test_window_geometry_is_independent_of_panel_radius(self):
        for theme in ("f40", "iss", "pantheon"):
            with self.subTest(theme=theme):
                targets = self.targets(theme)
                appearance = json.loads(targets[ACTIVE][1])
                style = appearance["style"]
                self.assertEqual((style["windowRadius"], style["gapInner"], style["gapOuter"]), (5, 3, 5))
                self.assertEqual(style["radius"], 5)
                generated = targets[".config/hypr/appearance.lua"][1]
                for token, value in (("windowRadius", 5), ("gapInner", 3), ("gapOuter", 5)):
                    self.assertIn(f'["{token}"] = {value}'.encode(), generated)
        path = self.root / "linux/appearance/themes/test-geometry.json"
        theme = json.loads((path.parent / "f40.json").read_bytes())
        theme["components"] = {"hyprland": {"style": {"windowRadius": 0, "gapInner": 6}}}
        theme["wallpaper"] = "f40"
        path.write_text(json.dumps(theme))
        targets = self.targets("test-geometry")
        self.assertIn(b'["windowRadius"] = 0', targets[".config/hypr/appearance.lua"][1])
        self.assertIn(b'["gapInner"] = 6', targets[".config/hypr/appearance.lua"][1])
        self.assertEqual(json.loads(targets[ACTIVE][1])["style"]["windowRadius"], 5)

    def test_foot_blur_respects_theme_and_component_overrides(self):
        path = self.root / "linux/appearance/themes/test-blur.json"
        original = json.loads((path.parent / "f40.json").read_bytes())
        for override in (
            {"style": {"blurEnabled": False}},
            {"components": {"hyprland": {"style": {"blurEnabled": False}}}},
            {"components": {"foot": {"style": {"blurEnabled": False}}}},
            {"components": {"foot": {"style": {"backgroundOpacity": 1.0}}}},
        ):
            with self.subTest(override=override):
                path.write_text(json.dumps(dict(original, wallpaper="f40", **override)))
                ini = configparser.ConfigParser()
                ini.read_string(self.targets("test-blur")[".config/foot/foot.ini"][1].decode())
                self.assertEqual(ini["colors-dark"]["blur"], "no")

    def test_component_profiles_and_wallpaper_independence(self):
        path = self.root / "linux/appearance/themes/test-pixel.json"
        a = json.loads((path.parent / "f40.json").read_bytes())
        a.update(name="Test pixel", wallpaper="iss", style={"radius":0},
                 components={"dock":{"variant":"pixel","style":{"padding":4}},
                             "foot":{"style":{"terminalFontSize":12}}})
        path.write_text(json.dumps(a))
        t = self.targets("test-pixel", wallpaper="pantheon")
        state = json.loads(t[ACTIVE][1])
        self.assertEqual(state["wallpaperId"], "pantheon")
        self.assertEqual(state["style"]["radius"], 0)
        self.assertEqual(state["components"]["dock"]["variant"], "pixel")
        self.assertIn(b":size=12", t[".config/foot/foot.ini"][1])
        self.assertIn(b'["radius"] = 0', t[".config/hypr/appearance.lua"][1])
        before = self.targets()
        self.assertEqual(t[".config/hypr/keybinds.lua"], before[".config/hypr/keybinds.lua"])
        self.assertEqual(t[".config/hypr/programs.lua"], before[".config/hypr/programs.lua"])

    def test_theme_selection_persist_preview_verify_and_reset(self):
        self.apply()
        active = self.home / ACTIVE
        baseline = active.read_bytes()
        self.apply(action="diff", theme="iss")
        self.assertEqual(active.read_bytes(), baseline)
        self.apply(theme="iss", palette="wallpaper", wallpaper="pantheon")
        a = json.loads(active.read_bytes())
        self.assertEqual((a["theme"], a["paletteMode"], a["wallpaperId"]), ("iss","wallpaper","pantheon"))
        self.apply(action="verify")
        self.apply(theme="f40")
        a = json.loads(active.read_bytes())
        self.assertEqual((a["theme"],a["paletteMode"],a["wallpaperId"]), ("f40","wallpaper","pantheon"))
        self.apply(palette="fixed", wallpaper="default")
        self.assertEqual(active.read_bytes(), baseline)
        self.apply(action="verify")

    def test_failure_recovers_theme_and_files(self):
        self.apply()
        state = self.home / deploy.STATE_DIR / "state.json"
        before = state.read_bytes()
        active = self.home / ACTIVE
        initial = active.read_bytes()
        def fail(home, targets, action, executable):
            simulated_runner(home, targets, action, executable)
            raise RuntimeError("injected failure")
        with self.assertRaisesRegex(RuntimeError, "injected"):
            deploy.execute(self.home, "vm", "apply", root=self.root, runner=fail, theme="iss")
        self.assertEqual(state.read_bytes(), before)
        self.assertEqual(active.read_bytes(), initial)

    def test_invalid_profiles_and_images(self):
        for theme, mode, wallpaper in (("../f40","fixed",None),("f40","wrong",None),("f40","fixed","../iss")):
            with self.subTest(theme=theme, mode=mode), self.assertRaises(ValueError):
                resolve_appearance(self.root, theme, mode, wallpaper)
        path = self.root / "linux/appearance/themes/f40.json"
        orig = json.loads(path.read_text())
        for change in ({"style":{"gapInner":999}}, {"style":{"windowRadius":-1}}, {"style":{"terminalFontSize":0}}, {"components":{"dock":{"variant":"../x"}}},
                       {"components":{"foot":{"variant":"pixel"}}}, {"name":3}, {"colors":dict(orig.get("colors", {}),text="#invalid")}):
            path.write_text(json.dumps(dict(orig, **change)))
            with self.subTest(change=change), self.assertRaises(ValueError):
                resolve_appearance(self.root)
        path.write_text(json.dumps(orig))
        with self.assertRaises((ValueError, subprocess.CalledProcessError)):
            decode_image(b"RIFF\0\0\0\0WEBP")

    def test_inactive_adapters_not_deployed(self):
        plan = resolve(self.root, "vm")
        plan["selected"] = [x for x in plan["selected"] if x not in {"yazi","zed","foot"}]
        t, _ = collect(self.root, plan)
        for tname in (".config/yazi/theme.toml", ".config/zed/themes/personal-desktop.json", ".config/foot/foot.ini"):
            self.assertNotIn(tname, t)

    def test_live_refresh_success_and_post_commit_failure(self):
        with patch.object(deploy.subprocess, "run") as run:
            run.return_value.stdout = ""
            deploy.refresh_live(self.home)
            self.assertEqual(run.call_args_list[0].args[0], ["hyprctl", "reload"])
            self.assertEqual(run.call_args_list[2].args[0][0], "bash")
            self.assertEqual(run.call_args_list[3].args[0][-1], "start")
            run.return_value.stdout = "invalid config"
            with self.assertRaisesRegex(ValueError,"Files committed"):
                deploy.refresh_live(self.home)

    def test_full_refresh_reloads_committed_cursor(self):
        from types import SimpleNamespace
        self.apply()
        appearance=deploy.runtime_payload(self.home)["appearance"]
        style=appearance["style"]
        theme=style["cursorTheme"]
        (self.home/".icons"/theme/"cursors").mkdir(parents=True)
        calls=[]
        def run(argv,**kwargs):
            calls.append(argv)
            return SimpleNamespace(stdout="ok" if argv[:2]==["hyprctl","setcursor"] else "")
        with patch.object(deploy.subprocess,"run",side_effect=run), patch("appearance.live_preview.shutil.which",return_value="/usr/bin/gsettings"):
            self.assertFalse(deploy.refresh_live(self.home,self.root))
        size=str(style["cursorSize"])
        self.assertIn(["hyprctl","setcursor",theme,size],calls)
        self.assertIn(["gsettings","set","org.gnome.desktop.interface","cursor-size",size],calls)
        self.assertLess(calls.index(["hyprctl","reload"]),calls.index(["hyprctl","setcursor",theme,size]))

    def test_wallpaper_reuses_existing_daemon(self):
        self.apply()
        runtime = self.home / "runtime"
        runtime.mkdir(mode=0o700)
        bin_dir = self.home / "bin"
        bin_dir.mkdir()
        log = self.home / "commands"
        for name in ("awww", "awww-daemon"):
            p = bin_dir / name
            p.write_text('#!/bin/sh\nprintf "%s %s\\n" "${0##*/}" "$*" >> "$TEST_LOG"\n')
            p.chmod(0o700)
        env = dict(os.environ, HOME=str(self.home), XDG_RUNTIME_DIR=str(runtime),
                   WAYLAND_DISPLAY="wayland-test", TEST_LOG=str(log),
                   PATH=str(bin_dir)+os.pathsep+os.environ["PATH"])
        subprocess.run(["bash", str(self.home / ".config/personal-desktop/appearance/wallpaper.sh")],
                       check=True, env=env, timeout=10)
        self.assertIn("awww img --transition-type none ", log.read_text())
        self.assertNotIn("awww-daemon", log.read_text())

    def test_wallpaper_daemon_failure_reported(self):
        self.apply()
        runtime = self.home / "runtime"
        runtime.mkdir(mode=0o700)
        bin_dir = self.home / "bin"
        bin_dir.mkdir()
        for name in ("awww", "awww-daemon"):
            path = bin_dir / name
            path.write_text("#!/bin/sh\nexit 1\n")
            path.chmod(0o700)
        env = dict(os.environ, HOME=str(self.home), XDG_RUNTIME_DIR=str(runtime), WAYLAND_DISPLAY="wayland-test",
                   PATH=str(bin_dir)+os.pathsep+os.environ["PATH"])
        result = subprocess.run(["bash", str(self.home / ".config/personal-desktop/appearance/wallpaper.sh")],
                                env=env, capture_output=True, text=True, timeout=10)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("awww did not become ready", result.stderr)
        self.assertTrue(list(runtime.glob("configs-awww-*")))


    def test_live_app_overlay_is_reversible_and_conflict_safe(self):
        from appearance.live_preview import render_apps
        import copy
        self.apply()
        state=deploy.state_path(self.home)/"state.json"
        state_before=state.read_bytes()
        original=resolve_appearance(self.root)
        edited=copy.deepcopy(original)
        edited["style"].update(terminalFontSize=14,padding=6)
        edited["colors"]["accent"]="#123456"
        prior={target:(self.home/target).read_bytes() for target in deploy.PREVIEW_TARGETS}
        rendered=render_apps(self.root,self.home,edited)
        self.assertEqual(deploy.overlay_preview_files(self.home,rendered),[])
        self.assertIn(b"size=14", (self.home/".config/foot/foot.ini").read_bytes())
        self.assertIn(b"#123456", (self.home/".config/zed/themes/personal-desktop.json").read_bytes())
        self.assertIn(b"240=123456", (self.home/".config/foot/foot.ini").read_bytes())
        self.assertEqual((self.home/".config/starship.toml").read_bytes(),prior[".config/starship.toml"])
        self.assertEqual(state.read_bytes(),state_before)
        # Preview another value, then restore the exact original committed bytes.
        edited["style"]["terminalFontSize"]=16
        deploy.overlay_preview_files(self.home,render_apps(self.root,self.home,edited))
        with deploy.lock(deploy.state_path(self.home)):
            deploy.restore_preview_files(self.home)
        self.assertEqual({target:(self.home/target).read_bytes() for target in prior},prior)
        self.assertFalse(deploy.preview_journal(self.home).exists())
        deploy.overlay_preview_files(self.home,rendered)
        self.apply()
        self.assertEqual({target:(self.home/target).read_bytes() for target in prior},prior)
        deploy.overlay_preview_files(self.home,rendered)
        path=self.home/".config/foot/foot.ini"
        path.write_bytes(b"# local edit")
        with deploy.lock(deploy.state_path(self.home)), self.assertRaisesRegex(ValueError,"changed externally"):
            deploy.restore_preview_files(self.home)
        self.assertEqual(path.read_bytes(),b"# local edit")
        self.assertTrue(deploy.preview_journal(self.home).exists())

    def test_compatible_theme_refresh_does_not_restart_or_reload(self):
        from types import SimpleNamespace
        self.apply()
        previous=deploy.runtime_payload(self.home)
        self.apply(theme="iss")
        current=deploy.runtime_payload(self.home)
        self.assertNotEqual(previous["revision"],current["revision"])
        self.assertEqual(previous["codeRevision"],current["codeRevision"])
        self.assertEqual(previous["nativeRevision"],current["nativeRevision"])
        commands=[]
        def run(argv, **kwargs):
            commands.append(argv)
            if argv[-1]=="status":
                return SimpleNamespace(stdout=json.dumps({k:previous[k] for k in ("revision","codeRevision","nativeRevision")}))
            if argv[-1]=="currentNativeAppearance":
                return SimpleNamespace(stdout=json.dumps(previous["appearance"]))
            if "commitRuntime" in argv:
                self.assertEqual(json.loads(argv[-1])["appearance"]["theme"],"iss")
                return SimpleNamespace(stdout="true")
            return SimpleNamespace(stdout="ok",stderr="")
        with patch.object(deploy.subprocess,"run",side_effect=run):
            self.assertTrue(deploy.hot_refresh(self.home,self.root))
        self.assertFalse(any(argv[0]=="bash" or argv[:2]==["hyprctl","reload"] for argv in commands))
        self.assertTrue(any("commitRuntime" in argv for argv in commands))


@unittest.skipUnless(all(shutil.which(x) for x in ("chezmoi","Hyprland","foot")) and os.geteuid()!=0,
                     "Real Chezmoi, Hyprland and Foot required")
class AppearanceIntegration(unittest.TestCase):
    def test_real_chezmoi_theme_switch(self):
        with tempfile.TemporaryDirectory() as d:
            home = deploy.safe_home(d)
            deploy.execute(home, "vm", "apply")
            deploy.execute(home, None, "apply", theme="iss", palette="wallpaper")
            self.assertEqual(json.loads((home/ACTIVE).read_bytes())["theme"], "iss")
            deploy.execute(home, None, "verify")
            deploy.execute(home, None, "apply", theme="f40", palette="fixed")
            deploy.execute(home, None, "verify")
