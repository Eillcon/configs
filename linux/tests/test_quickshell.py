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

from test_deploy import ROOT, STAGE7
from targets import collect, stage
from resolve import resolve

PREFIX = ".config/quickshell/personal/"
SETTINGS = PREFIX + "core/Settings.qml"


def property_data(content, name):
    line = next(line.strip() for line in content.decode().splitlines()
                if line.strip().startswith(f"readonly property var {name}: ("))
    return json.loads(line.split(": (", 1)[1][:-1])


def revision(content):
    line = next(line.strip() for line in content.decode().splitlines()
                if line.strip().startswith("readonly property string revision: "))
    return json.loads(line.split(": ", 1)[1])


class ShellTests(unittest.TestCase):
    def test_exact_inventory(self):
        targets, _ = collect(ROOT, resolve(ROOT, "vm"))
        self.assertEqual({p for p in targets if p.startswith(PREFIX)}, STAGE7 - {".config/hypr/shell.lua"})
        self.assertTrue(all(targets[p][1].strip() for p in STAGE7))
        self.assertIn(b"active: false", targets[PREFIX + "shell.qml"][1])
        for name in ("panel", "dock", "island", "launcher", "lock", "settings", "services"):
            self.assertFalse(any(p.startswith(PREFIX + name + "/") for p in targets))

    def test_generated_contract_and_revision(self):
        plan = resolve(ROOT, "vm")
        revisions = set()
        for theme in ("f40", "iss", "pantheon"):
            targets, _ = collect(ROOT, plan, theme)
            content = targets[SETTINGS][1]
            self.assertEqual(property_data(content, "appearance"),
                             json.loads(targets[".config/personal-desktop/appearance/active.json"][1]))
            self.assertEqual(property_data(content, "launchArgv"), plan["launch_argv"])
            self.assertEqual(property_data(content, "roles"), plan["roles"])
            self.assertEqual(property_data(content, "shortcuts"),
                             json.loads(targets[".config/personal-desktop/shortcuts.json"][1]))
            self.assertEqual(content, collect(ROOT, plan, theme)[0][SETTINGS][1])
            revisions.add(revision(content))
        self.assertEqual(len(revisions), 3)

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
            for target in STAGE7:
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
-n) printf '{"revision":"%s"}\\n' "$TEST_REVISION" > "$HOME/ready"
    echo launch >> "$HOME/log" ;;
kill) rm -f "$HOME/ready"; echo stop >> "$HOME/log" ;;
*) exit 1 ;;
esac
""")
            mock.chmod(0o700)
            env = dict(os.environ, HOME=str(home), XDG_RUNTIME_DIR=str(runtime), WAYLAND_DISPLAY="wayland-test",
                       PATH=str(bin_dir)+os.pathsep+os.environ["PATH"], TEST_REVISION=revision(targets[SETTINGS][1]))
            script = home / (PREFIX + "session.sh")
            for _ in range(2):
                subprocess.run(["bash", str(script), "start"], check=True, env=env, timeout=15)
            self.assertEqual((home/"log").read_text(), "launch\n")
            subprocess.run(["bash", str(script), "stop"], check=True, env=env, timeout=15)
            self.assertEqual((home/"log").read_text(), "launch\nstop\n")


@unittest.skipUnless(shutil.which("qs") and os.environ.get("WAYLAND_DISPLAY") and os.environ.get("XDG_RUNTIME_DIR"),
                     "Installed Quickshell and a live Wayland session required")
class LiveShellTests(unittest.TestCase):
    def test_actual_qml_preview_ipc_reload_and_cleanup(self):
        """Dedicated temporary config, never control/kill the personal instance."""
        with tempfile.TemporaryDirectory(prefix="configs-stage7-test-") as d:
            root = Path(d)
            plan = resolve(ROOT, "vm")
            selected, _ = collect(ROOT, plan)
            stage(root, {k:v for k,v in selected.items() if k.startswith(PREFIX)})
            directory = root / "dot_config/quickshell/personal"
            logfile = root / "runtime.log"
            with logfile.open("wb") as log:
                process = subprocess.Popen(["qs", "-n", "-p", str(directory)], stdout=log, stderr=subprocess.STDOUT)
                def ipc(method):
                    return subprocess.run(["qs","ipc","-p",str(directory),"call","desktop",method],
                                          check=True, capture_output=True, text=True, timeout=4).stdout.strip()
                def wait_for(predicate, limit=12):
                    last = None
                    deadline = time.monotonic() + limit
                    while time.monotonic() < deadline and process.poll() is None:
                        try:
                            state = json.loads(ipc("status"))
                            if predicate(state):
                                return state
                            last = state
                        except (ValueError, subprocess.SubprocessError) as exc:
                            last = str(exc)
                        time.sleep(0.2)
                    self.fail(f"Quickshell readiness failure: {last}\n{logfile.read_text(errors='replace')[-4000:]}")
                try:
                    s = wait_for(lambda x: x["revision"] == revision(selected[SETTINGS][1]))
                    self.assertFalse(s["preview"])
                    self.assertEqual(s["terminal"], plan["launch_argv"]["terminal"])
                    for _ in range(2):
                        ipc("togglePreview")
                        wait_for(lambda x: x["preview"] and x["previewReady"])
                        ipc("closePreview")
                        wait_for(lambda x: not x["preview"] and not x["previewReady"])
                    # Replace generated settings only, exercise actual Quickshell watch/reload.
                    ipc("togglePreview")
                    wait_for(lambda x: x["previewReady"])
                    new, _ = collect(ROOT, plan, "iss")
                    settings = directory / "core/Settings.qml"
                    replacement = settings.with_suffix(".new")
                    replacement.write_bytes(new[SETTINGS][1])
                    replacement.replace(settings)
                    wait_for(lambda x: x["theme"] == "iss" and x["revision"] == revision(new[SETTINGS][1]), limit=15)
                    ipc("closePreview")
                    wait_for(lambda x: not x["previewReady"])
                    ipc("togglePreview")
                    wait_for(lambda x: x["previewReady"])
                    ipc("closePreview")
                    wait_for(lambda x: not x["previewReady"])
                finally:
                    if process.poll() is None:
                        process.terminate()
                        try:
                            process.wait(timeout=5)
                        except subprocess.TimeoutExpired:
                            process.kill()
                            process.wait(timeout=5)
                    # Assert process exit; never use broad killall/pkill.
                    self.assertIsNotNone(process.poll())
                errors = re.findall(r"(?im)^.*(?:TypeError:|ReferenceError:|is not a type|Cannot assign|Binding loop detected).*",
                                    logfile.read_text(errors="replace"))
                self.assertFalse(errors, "\n".join(errors[-15:]))
