"""Exact Stage 7 inventory, generated contract, startup mocks and actual Wayland smoke."""
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

from test_deploy import ROOT, STAGE7, STAGE8
from targets import collect
from resolve import resolve

PREFIX = ".config/quickshell/personal/"
SETTINGS = PREFIX + "core/Settings.qml"


def property_data(content, name):
    line = next(line.strip() for line in content.decode().splitlines()
                if line.strip().startswith((f"readonly property var {name}: (", f"property var {name}: (")))
    return json.loads(line.split(": (", 1)[1][:-1])


def revision(content):
    line = next(line.strip() for line in content.decode().splitlines()
                if line.strip().startswith("readonly property string revision: "))
    return json.loads(line.split(": ", 1)[1])


class ShellTests(unittest.TestCase):
    def test_exact_inventory(self):
        targets, _ = collect(ROOT, resolve(ROOT, "vm"))
        self.assertEqual({p for p in targets if p.startswith(PREFIX)}, (STAGE7 | STAGE8) - {".config/hypr/shell.lua"})
        self.assertTrue(all(targets[p][1].strip() for p in STAGE7 | STAGE8))
        self.assertIn(b"active: false", targets[PREFIX + "shell.qml"][1])
        for name in ("dock", "launcher", "lock", "services"):
            self.assertFalse(any(p.startswith(PREFIX + name + "/") for p in targets))

    def test_settings_binding_and_deployment(self):
        targets, _ = collect(ROOT, resolve(ROOT, "vm"))
        self.assertIn(PREFIX + "settings/SettingsView.qml", targets)
        self.assertIn(b'["action"] = "settings"', targets[".config/hypr/shortcuts.lua"][1])
        self.assertIn(b'qs ipc -c personal call settings toggle', targets[".config/hypr/shell.lua"][1])
        self.assertIn(b'target: "settings"', targets[PREFIX + "shell.qml"][1])

    def assert_generated_catalog(self, root):
        plan = resolve(root, "vm")
        theme_ids = {p.stem for p in (root / "linux/appearance/themes").glob("*.json")}
        self.assertTrue(theme_ids)
        revisions = set()
        for theme in sorted(theme_ids):
            targets, _ = collect(root, plan, theme)
            content = targets[SETTINGS][1]
            self.assertEqual(property_data(content, "baseAppearance"),
                             json.loads(targets[".config/personal-desktop/appearance/active.json"][1]))
            self.assertIn(b"readonly property var appearance: previewAppearance || committedAppearance", content)
            self.assertIn(b"property var previewAppearance: null", content)
            catalog = property_data(content, "themeCatalog")
            self.assertEqual(set(catalog), theme_ids)
            self.assertEqual(catalog[theme]["colors"], property_data(content, "baseAppearance")["colors"])
            self.assertEqual(property_data(content, "launchArgv"), plan["launch_argv"])
            self.assertEqual(property_data(content, "roles"), plan["roles"])
            self.assertEqual(property_data(content, "shortcuts"),
                             json.loads(targets[".config/personal-desktop/shortcuts.json"][1]))
            self.assertEqual(content, collect(root, plan, theme)[0][SETTINGS][1])
            revisions.add(revision(content))
        self.assertEqual(len(revisions), len(theme_ids))

    def test_generated_contract_and_revision(self):
        self.assert_generated_catalog(ROOT)

    def test_generated_catalog_includes_custom_theme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("linux", "apps", "hardware"):
                shutil.copytree(ROOT / name, root / name)
            themes = root / "linux/appearance/themes"
            custom = json.loads((themes / "f40.json").read_text())
            custom["name"] = "Catalog regression test"
            custom["wallpaper"] = "f40"
            candidate = themes / "catalog-regression-test.json"
            while candidate.exists():
                candidate = candidate.with_name(candidate.stem + "-x.json")
            candidate.write_text(json.dumps(custom))
            self.assert_generated_catalog(root)

    def test_panel_profile_contract_and_validation(self):
        plan = resolve(ROOT, "vm")
        targets, _ = collect(ROOT, plan)
        content = targets[SETTINGS][1]
        self.assertIn(b"readonly property var panel: appearance.panel", content)
        data = property_data(content, "baseAppearance")["panel"]
        from appearance.generate import resolve_appearance
        self.assertEqual(data, resolve_appearance(ROOT)["panel"])
        self.assertEqual((data["height"], data["sideMargin"], data["islandWidth"], data["opacity"]), (24, 3, 240, 0.6))
        self.assertEqual((data["spacing"], data["sideTopInset"], data["workspaceDot"], data["workspaceActiveWidth"],
                          data["workspaceSpacing"], data["workspacePadding"], data["trayPadding"]), (8, 3, 6, 22, 8, 20, 3))
        self.assertEqual(len([key for key in property_data(targets[SETTINGS][1], "shortcuts")["native"]
                              if re.fullmatch(r"workspace_[0-9]+", key)]), 10)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("linux", "apps", "hardware"):
                shutil.copytree(ROOT/name, root/name)
            p = root / "linux/quickshell/panel.json"
            before = revision(collect(root, resolve(root, "vm"))[0][SETTINGS][1])
            data["height"] = 28
            p.write_text(json.dumps(data))
            after = revision(collect(root, resolve(root, "vm"))[0][SETTINGS][1])
            self.assertNotEqual(before, after)
            data["height"] = -1
            p.write_text(json.dumps(data))
            with self.assertRaisesRegex(ValueError, "Invalid panel height"):
                collect(root, resolve(root, "vm"))

    def test_preflight_source_changes_revision(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("linux", "apps", "hardware"):
                shutil.copytree(ROOT/name, root/name)
            plan = resolve(root, "vm")
            before = revision(collect(root, plan)[0][SETTINGS][1])
            p = root / "linux/quickshell/components/Button.qml"
            p.write_text(p.read_text() + "\n// test revision\n")
            self.assertNotEqual(before, revision(collect(root, plan)[0][SETTINGS][1]))

    def test_mock_shell_start_and_reuse(self):
        with tempfile.TemporaryDirectory() as d:
            home = Path(d)
            targets, _ = collect(ROOT, resolve(ROOT, "vm"))
            for target in STAGE7 | STAGE8:
                p = home / target
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_bytes(targets[target][1])
            runtime = home / "runtime"
            runtime.mkdir(mode=0o700)
            bin_dir = home / "bin"
            bin_dir.mkdir()
            mock = bin_dir / "qs"
            mock.write_text("""#!/bin/sh
case "$1" in
ipc) test -f "$HOME/ready" && cat "$HOME/ready" ;;
--private-check-compat) exit 0 ;;
-n) printf '{"revision":"%s"}\\n' "$TEST_REVISION" > "$HOME/ready"
    echo launch >> "$HOME/log" ;;
kill) rm -f "$HOME/ready"; echo stop >> "$HOME/log" ;;
*) exit 1 ;;
esac
""")
            mock.chmod(0o700)
            env = dict(os.environ, HOME=str(home), XDG_RUNTIME_DIR=str(runtime), WAYLAND_DISPLAY="wayland-test",
                       PATH=str(bin_dir)+os.pathsep+os.environ["PATH"], TEST_REVISION=revision(targets[SETTINGS][1]),
                       CONFIGS_SHELL_TEST="1")
            script = home / (PREFIX + "session.sh")
            for _ in range(2):
                subprocess.run(["bash", str(script), "start"], check=True, env=env, timeout=15)
            self.assertEqual((home/"log").read_text(), "launch\n")
            changed, _ = collect(ROOT, resolve(ROOT, "vm"), "iss")
            (home / SETTINGS).write_bytes(changed[SETTINGS][1])
            env["TEST_REVISION"] = revision(changed[SETTINGS][1])
            subprocess.run(["bash", str(script), "start"], check=True, env=env, timeout=15)
            self.assertEqual((home/"log").read_text(), "launch\nstop\nlaunch\n")
            subprocess.run(["bash", str(script), "start"], check=True, env=env, timeout=15)
            self.assertEqual((home/"log").read_text(), "launch\nstop\nlaunch\n")
            subprocess.run(["bash", str(script), "stop"], check=True, env=env, timeout=15)
            self.assertEqual((home/"log").read_text(), "launch\nstop\nlaunch\nstop\n")



@unittest.skipUnless(shutil.which("qs") and os.environ.get("WAYLAND_DISPLAY") and os.environ.get("XDG_RUNTIME_DIR"),
                     "Installed Quickshell and a live Wayland session required")
class LiveShellTests(unittest.TestCase):
    def test_actual_qml_preview_ipc_reload_and_cleanup(self):
        """Use the real production lifecycle helper, isolated from the personal config."""
        with tempfile.TemporaryDirectory(prefix="configs-stage7-test-") as d:
            home = Path(d)
            plan = resolve(ROOT, "vm")
            selected, _ = collect(ROOT, plan)
            for target, (_, data) in selected.items():
                if target.startswith(PREFIX) or target.startswith(".local/share/wallpapers/"):
                    p = home / target
                    p.parent.mkdir(parents=True, exist_ok=True)
                    p.write_bytes(data)
            directory = home / PREFIX
            script = directory / "session.sh"
            env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
                       XDG_STATE_HOME=str(home / ".local/state"), XDG_DATA_HOME=str(home / ".local/share"),
                       XDG_CACHE_HOME=str(home / ".cache"), CONFIGS_SHELL_TEST="1")
            # Keep the live compositor runtime directory/display, isolate config and state.
            def ipc(method, check=True, target="desktop", args=()):
                return subprocess.run(["qs","ipc","-p",str(directory),"call",target,method,*args],
                                      check=check, capture_output=True, text=True, timeout=4, env=env)
            def logs():
                try:
                    result = subprocess.run(["qs","log","-p",str(directory)], env=env,
                                            capture_output=True, text=True, errors="replace", timeout=5)
                    return result.stdout + result.stderr
                except subprocess.SubprocessError:
                    return ""
            def shell_command(action):
                result = subprocess.run(["bash",str(script),action], env=env, capture_output=True,
                                        text=True, timeout=150)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr + logs()[-4000:])
            def wait_for(predicate, limit=12):
                last = None
                deadline = time.monotonic() + limit
                while time.monotonic() < deadline:
                    try:
                        state = json.loads(ipc("status").stdout)
                        if predicate(state):
                            return state
                        last = state
                    except (ValueError, subprocess.SubprocessError) as exc:
                        last = str(exc)
                    time.sleep(0.2)
                self.fail(f"Quickshell readiness failure: {last}\n{logs()[-4000:]}")
            def assert_no_qml_errors():
                errors = re.findall(r"(?im)^.*(?:TypeError:|ReferenceError:|is not a type|Cannot assign|Binding loop detected).*",
                                    logs())
                self.assertFalse(errors, "\n".join(errors[-15:]))
            try:
                shell_command("start")
                s = wait_for(lambda x: x["revision"] == revision(selected[SETTINGS][1]))
                self.assertFalse(s["preview"])
                self.assertGreater(s["panelCount"], 0)
                self.assertTrue(all(not p["visible"] and p["height"] == 24 for p in s["panels"]))
                for p in s["panels"]:
                    ids = p["connectivity"]
                    self.assertEqual(ids, [id for id in ("network", "bluetooth", "battery", "volume") if id in ids])
                    self.assertIn("network", ids)
                    g = p["geometry"]
                    self.assertGreater(g["width"], 0)
                    self.assertGreater(g["leftWidth"], 0)
                    self.assertAlmostEqual(g["islandX"] + g["islandWidth"] / 2, g["width"] / 2, delta=1)
                    self.assertAlmostEqual(g["islandX"] - (g["leftX"] + g["leftWidth"]), 8, delta=1)
                    self.assertGreater(g["bellWidth"], 0)
                    self.assertAlmostEqual(g["bellX"] - (g["islandX"] + g["islandWidth"]), 8, delta=1)
                    self.assertAlmostEqual(g["rightX"] - (g["bellX"] + g["bellWidth"]), 8, delta=1)
                    self.assertEqual((g["sideY"], g["sideHeight"]), (3, 21))
                if shutil.which("nmcli"):
                    devices = subprocess.run(["nmcli", "-t", "-f", "TYPE,STATE", "device", "status"],
                                             capture_output=True, text=True, timeout=5,
                                             env=dict(os.environ, LC_ALL="C"))
                    if devices.returncode == 0:
                        links = devices.stdout.splitlines()
                        expected = ("wired" if any(line.startswith("ethernet:connected") for line in links)
                                    else "wifi" if any(line.startswith("wifi:connected") for line in links) else None)
                        if expected:
                            wait_for(lambda x: all(p["networkKind"] == expected for p in x["panels"]))
                self.assertEqual(s["terminal"], plan["launch_argv"]["terminal"])
                for _ in range(2):
                    ipc("togglePreview")
                    wait_for(lambda x: x["preview"] and x["previewReady"])
                    ipc("closePreview")
                    wait_for(lambda x: not x["preview"] and not x["previewReady"])
                ipc("toggle", target="notifications")
                wait_for(lambda x: x["notificationHistory"])
                ipc("toggle", target="notifications")
                wait_for(lambda x: not x["notificationHistory"])
                ipc("toggle", target="settings")
                expanded=wait_for(lambda x: x["settings"] and x["settingsReady"] and x["settingsGeometry"]["footerFits"]
                                  and x["settingsExpansion"]["ready"] and x["settingsExpansion"]["height"]>=0.85*x["settingsExpansion"]["screenHeight"])
                self.assertTrue(expanded["settingsExpansion"]["attachedTop"])
                self.assertGreater(expanded["settingsExpansion"]["filletSize"],0)
                self.assertEqual(expanded["settingsExpansion"]["outlineWidth"],0)
                rails=expanded["settingsNavigation"]["appearance"]["manager"]
                self.assertGreaterEqual(rails["themeCount"],3)
                self.assertEqual(rails["presetCount"],2)
                self.assertIn("themeScroll",rails)
                self.assertIn("presetScroll",rails)
                self.assertAlmostEqual(expanded["settingsExpansion"]["width"],expanded["settingsSize"][0],delta=1)
                anchor_panel=next(p for p in expanded["panels"] if p["screen"]==expanded["settingsExpansion"]["screen"])
                self.assertAlmostEqual(anchor_panel["geometry"]["attachedWidth"],expanded["settingsExpansion"]["width"],delta=1)
                ipc("testEditTarget",target="settings",args=("preset",))
                wait_for(lambda x:x["settingsNavigation"]["appearance"]["target"]=="preset")
                ipc("testStepProfile",target="settings",args=("1",))
                alternate=wait_for(lambda x:x["settingsNavigation"]["appearance"]["manager"]["preset"]=="test-preset")
                self.assertEqual(alternate["settingsNavigation"]["appearance"]["manager"]["theme"],rails["theme"])
                ipc("testStepProfile",target="settings",args=("-1",))
                wait_for(lambda x:x["settingsNavigation"]["appearance"]["manager"]["preset"]=="minimal")
                ipc("testEditTarget",target="settings",args=("theme",))
                before=wait_for(lambda x:x["settingsNavigation"]["appearance"]["target"]=="theme")
                selected=before["settingsNavigation"]["appearance"]["manager"]["theme"]
                ipc("testStepProfile",target="settings",args=("1",))
                browsed=wait_for(lambda x:x["settingsNavigation"]["appearance"]["manager"]["theme"]!=selected)
                self.assertEqual(browsed["theme"],before["theme"])
                ipc("testStepProfile",target="settings",args=("-1",))
                wait_for(lambda x:x["settingsNavigation"]["appearance"]["manager"]["theme"]==selected)
                ipc("testUnrestrictedColors",target="settings")
                wait_for(lambda x:x["settingsColors"][0].endswith("111111")
                         and x["settingsColors"][1]=="#111111" and abs(x["settingsOpacity"]-0.2)<0.01)
                ipc("cancelPreview",target="settings")
                wait_for(lambda x:x["settingsColors"]==before["settingsColors"])
                # Layer-shell configure events are asynchronous. Capture the settled
                # baseline after the preceding preview has been cancelled.
                def settled_settings(x):
                    g = x["settingsGeometry"]
                    e = x["settingsExpansion"]
                    return (g and e and e["ready"] and g["footerFits"]
                            and g["padding"] == before["settingsGeometry"]["padding"]
                            and g["fontSize"] == before["settingsGeometry"]["fontSize"]
                            and abs(e["width"] - x["settingsSize"][0]) <= 1
                            and abs(e["height"] - x["settingsSize"][1]) <= 1)
                wait_for(settled_settings)
                time.sleep(0.5)
                before = wait_for(settled_settings)
                ipc("testLiveStyle", target="settings")
                live=wait_for(lambda x: x["appearancePadding"]==6 and x["settingsGeometry"]["padding"]==6
                              and all(p["geometry"]["radius"]==2 and p["geometry"]["workspacePadding"]==12 and p["geometry"]["border"]==2 and p["geometry"]["indicator"]=="numbers"
                                      and p["geometry"]["accent"]=="#123456"
                                      and abs(p["geometry"]["opacity"]-0.72)<0.01 for p in x["panels"]))
                self.assertEqual(live["settingsGeometry"]["fontSize"],9)
                ipc("cancelPreview", target="settings")
                restored_style = wait_for(lambda x: x["appearancePadding"] == before["appearancePadding"]
                                          and settled_settings(x)
                                          and x["settingsColors"] == before["settingsColors"]
                                          and abs(x["settingsOpacity"] - before["settingsOpacity"]) < 0.01)
                # The compositor may negotiate a different surface size after a
                # preview. Verify the restored requested geometry against the
                # actual surface, rather than an earlier configure event.
                self.assertAlmostEqual(restored_style["settingsExpansion"]["width"], restored_style["settingsSize"][0], delta=1)
                self.assertAlmostEqual(restored_style["settingsExpansion"]["height"], restored_style["settingsSize"][1], delta=1)
                ipc("stressPreview", target="settings")
                wait_for(lambda x: x["appearancePadding"] == 100 and x["settingsGeometry"]["footerFits"])
                after = json.loads(ipc("status").stdout)
                self.assertTrue(after["settingsGeometry"]["footerFits"])
                self.assertEqual(after["appearancePadding"], 100)
                ipc("cancelPreview", target="settings")
                wait_for(lambda x: x["appearancePadding"] == before["appearancePadding"] and x["settingsGeometry"]["footerFits"])
                ipc("testDrafts", target="settings")
                dirty=wait_for(lambda x: x["settingsPendingCount"] == 3 and x["settingsActions"]["accented"])
                for action in ("apply","clear"):
                    self.assertIn(dirty["settingsActions"][action], (dirty["settingsActions"]["accent"],dirty["settingsActions"]["accentHover"]))
                ipc("testClear",target="settings")
                wait_for(lambda x:x["settingsReady"] and x["settingsPendingCount"]==0 and not x["settingsActions"]["accented"])
                ipc("testDrafts",target="settings")
                wait_for(lambda x:x["settingsPendingCount"]==3)
                ipc("testApply",target="settings")
                applied=wait_for(lambda x: x["settingsReady"] and not x["settingsConfirming"] and x["settingsPendingCount"]==0)
                self.assertEqual(applied["shellInstance"],before["shellInstance"])
                ipc("testDrafts", target="settings")
                wait_for(lambda x: x["settingsPendingCount"] == 3)
                self.assertEqual(ipc("closeForShortcut", target="settings").stdout.strip(),"true")
                # The IPC state changes immediately; layer-shell configure/resize is asynchronous.
                confirmed = wait_for(lambda x: x["settingsConfirming"] and x["settingsPendingCount"] == 3
                                     and x["settingsSize"][0] < before["settingsSize"][0]
                                     and x["settingsSize"][1] < before["settingsSize"][1] / 2)
                self.assertTrue(any(label.startswith("Preset: Minimal") for label in confirmed["settingsPendingLabels"]))
                self.assertTrue(any(label.startswith("Theme: ") for label in confirmed["settingsPendingLabels"]))
                self.assertLess(confirmed["settingsSize"][0], before["settingsSize"][0])
                self.assertLess(confirmed["settingsSize"][1], before["settingsSize"][1] / 2)
                ipc("testDiscard", target="settings")
                wait_for(lambda x: not x["settings"] and not x["settingsReady"])
                ipc("toggle", target="settings")
                wait_for(lambda x: x["settingsReady"])
                ipc("reopen",target="settings",args=(json.dumps({"section":6}),))
                wait_for(lambda x: x["settingsNavigation"]["section"]==6)
                nav={"section":0,"query":"", "pinned":True,"search":False,"appearance":{"category":2,"scope":"hover","target":"preset","managing":False,"scroll":0}}
                ipc("reopen",target="settings",args=(json.dumps(nav),))
                saved_nav=wait_for(lambda x: x["settingsNavigation"]["appearance"]["category"]==2 and x["settingsNavigation"]["appearance"]["target"]=="preset")["settingsNavigation"]
                ipc("testThemePicker",target="settings")
                wait_for(lambda x: x["themePicker"] and x["settingsReady"])
                ipc("testSelectTheme",target="settings",args=("iss",))
                switched=wait_for(lambda x: not x["themePicker"] and x["theme"]=="iss")
                self.assertEqual(switched["settingsNavigation"]["appearance"]["category"],saved_nav["appearance"]["category"])
                self.assertEqual(switched["settingsNavigation"]["appearance"]["target"],saved_nav["appearance"]["target"])
                self.assertTrue(switched["settingsNavigation"]["pinned"])
                self.assertNotIn("advanced", switched["settingsNavigation"])
                ipc("togglePreview")
                wait_for(lambda x: x["previewReady"] and not x["settingsReady"])
                ipc("closePreview")
                assert_no_qml_errors()
                ipc("togglePreview")
                wait_for(lambda x: x["previewReady"])
                new, _ = collect(ROOT, plan, "iss")
                settings = home / SETTINGS
                replacement = settings.with_suffix(".new")
                replacement.write_bytes(new[SETTINGS][1])
                replacement.replace(settings)
                # Patch the committed runtime data without reloading QML or replacing
                # any Wayland surfaces. The startup helper must also accept that revision.
                from deploy import runtime_payload
                runtime=runtime_payload(home)
                old_instance=json.loads(ipc("status").stdout)["shellInstance"]
                self.assertEqual(ipc("commitRuntime",args=(json.dumps(runtime),)).stdout.strip(),"true")
                live=wait_for(lambda x: x["theme"]=="iss" and x["revision"]==revision(new[SETTINGS][1]))
                self.assertEqual(live["shellInstance"],old_instance)
                shell_command("start")
                self.assertEqual(json.loads(ipc("status").stdout)["shellInstance"],old_instance)
                # Genuine code revision changes must still get a clean restart.
                old_revision=revision(new[SETTINGS][1])
                changed_revision="f"*64 if old_revision!="f"*64 else "e"*64
                settings.write_bytes(new[SETTINGS][1].replace(old_revision.encode(),changed_revision.encode()))
                shell_command("start")
                restarted=wait_for(lambda x: x["revision"]==changed_revision)
                self.assertNotEqual(restarted["shellInstance"],old_instance)
                # Exercise the same IPC used by the detached refresh helper after restart.
                ipc("reopen",target="settings",args=(json.dumps(saved_nav),))
                restored=wait_for(lambda x: x["settingsReady"] and x["settingsNavigation"]["appearance"]["category"]==2 and x["settingsNavigation"]["appearance"]["target"]=="preset")
                self.assertEqual(restored["settingsNavigation"]["pinned"],saved_nav["pinned"])
                self.assertEqual(ipc("closeForShortcut",target="settings").stdout.strip(),"true")
                wait_for(lambda x: not x["settingsReady"])
                ipc("closePreview")
                wait_for(lambda x: not x["previewReady"])
                ipc("togglePreview")
                wait_for(lambda x: x["previewReady"])
                ipc("closePreview")
                wait_for(lambda x: not x["previewReady"])
                assert_no_qml_errors()
            finally:
                # Exactly the isolated test config, never a broad killall/pkill.
                shell_command("stop")
                self.assertNotEqual(ipc("status", check=False).returncode, 0,
                                    "Temporary shell still responds after stop")
