"""Stage 5 deployment and Lua syntax checks."""
import ctypes
import ctypes.util
import json
import shutil
import sys
import tempfile
from pathlib import Path
import subprocess
import unittest
from test_deploy import ROOT, DeploymentTests as BaseDeploymentTests

sys.path.insert(0, str(ROOT / "tools"))
from shortcuts import load_shortcuts

class HyprlandTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("luac"), "Lua compiler not installed")
    def test_lua_syntax(self):
        for path in (ROOT / "linux/hyprland").glob("*.lua"):
            subprocess.run(["luac", "-p", str(path)], check=True)


    def test_native_bindings(self):
        """Exercise real Lua with a mock Hyprland API, when Lua is available."""
        registry = load_shortcuts(ROOT)
        values = ", ".join("[" + json.dumps(k) + "] = " + json.dumps(v["key"])
                           for k, v in registry["native"].items())
        layouts = ", ".join(json.dumps(v) for v in registry["layouts"])
        source = ("package.preload.shortcuts = function() return {native = {"
                  + values + "}, layouts = {" + layouts + "}} end\n"
                  + "REPO_ROOT = " + json.dumps(str(ROOT)) + "\n"
                  + (ROOT / "tests/hyprland_bindings.lua").read_text())
        executable = shutil.which("lua") or shutil.which("lua5.4")
        if executable:
            subprocess.run([executable, "-"], input=source, text=True, check=True)
            return
        library = ctypes.util.find_library("lua5.4")
        if not library:
            self.skipTest("No Lua 5.4 runtime installed")
        lua = ctypes.CDLL(library)
        lua.luaL_newstate.restype = ctypes.c_void_p
        lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
        lua.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
        lua.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int,
                                 ctypes.c_int, ctypes.c_ssize_t, ctypes.c_void_p]
        lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
        lua.lua_tolstring.restype = ctypes.c_char_p
        lua.lua_close.argtypes = [ctypes.c_void_p]
        state = lua.luaL_newstate()
        self.assertTrue(state)
        try:
            lua.luaL_openlibs(state)
            status = lua.luaL_loadstring(state, source.encode())
            if status == 0:
                status = lua.lua_pcallk(state, 0, 0, 0, 0, None)
            self.assertEqual(status, 0, lua.lua_tolstring(state, -1, None) if status else "")
        finally:
            lua.lua_close(state)

    def test_reserved_shortcuts(self):
        registry = load_shortcuts(ROOT)
        entries = registry["shortcuts"]
        keys = [entry["key"].lower() for entry in entries]
        self.assertEqual(len(keys), len(set(keys)))
        mapping = {entry["key"].lower(): entry["action"] for entry in entries}
        self.assertEqual(mapping["super + t"], "appearance")
        self.assertEqual(mapping["alt + tab"], "windowOverview")
        self.assertEqual(registry["native"]["layout"]["key"].lower(), "super + shift + tab")
        self.assertEqual(mapping["super + alt_l"], "controls")
        self.assertNotIn("super + space", mapping)
        removed = {"packages", "notes", "board", "pet", "widgets", "machines", "servers", "screentime"}
        self.assertFalse(removed.intersection(mapping.values()))

    def test_shortcut_conflicts(self):
        registry = load_shortcuts(ROOT)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "linux").mkdir()
            registry["native"]["layout"]["key"] = "SHIFT + ALT + q"
            (root / "linux/shortcuts.json").write_text(json.dumps(registry))
            with self.assertRaisesRegex(ValueError, "Conflicting shortcut"):
                load_shortcuts(root)

class HyprlandDeploymentTests(BaseDeploymentTests):
    def test_hyprland_targets(self):
        shared = self.repo / "linux/hyprland/monitors.lua"
        shared.write_bytes((ROOT / "linux/hyprland/monitors.lua").read_bytes())
        self.sync("--profile", "vm", "--apply")
        target = self.home / ".config/hypr"
        for source in (self.repo / "linux/hyprland").glob("*.lua"):
            self.assertEqual((target / source.name).read_bytes(), source.read_bytes())
        apps = (target / "selected_apps.lua").read_text()
        self.assertIn('terminal = { command = "foot", terminal = false }', apps)
        self.assertIn('file_manager = { command = "yazi", terminal = true }', apps)
        self.sync("--verify")

    def test_global_shortcut_deployment(self):
        self.sync("--profile", "vm", "--apply")
        global_map = self.home / ".config/personal-desktop/shortcuts.json"
        self.assertEqual(json.loads(global_map.read_text()), load_shortcuts(self.repo))
        lua = (self.home / ".config/hypr/shortcuts.lua").read_text()
        self.assertIn('["layout"] = "SUPER + SHIFT + Tab"', lua)
        source = self.repo / "linux/shortcuts.json"
        data = json.loads(source.read_text())
        data["native"]["layout"]["key"] = "SUPER + SHIFT + L"
        source.write_text(json.dumps(data))
        self.sync("--apply")
        self.assertIn('["layout"] = "SUPER + SHIFT + L"',
                      (self.home / ".config/hypr/shortcuts.lua").read_text())
        self.sync("--verify")

    def test_saved_vm_monitor_and_keyboard(self):
        override = self.repo / "hardware/vm/monitors.lua"
        override.write_bytes((ROOT / "hardware/vm/monitors.lua").read_bytes())
        shared = self.repo / "linux/hyprland/monitors.lua"
        shared.write_bytes((ROOT / "linux/hyprland/monitors.lua").read_bytes())
        self.sync("--profile", "vm", "--apply")
        self.assertIn("1920x1080@60", self.monitor.read_text())
        self.assertIn("Red Hat Inc. QEMU Monitor", self.monitor.read_text())
        self.assertIn('kb_layout = "gb"', (self.home / ".config/hypr/input.lua").read_text())
        self.sync("--verify")
        self.sync("--profile", "desktop", "--apply")
        self.assertEqual(self.monitor.read_bytes(), shared.read_bytes())

    def test_empty_monitor_does_not_skip_compositor(self):
        self.sync("--profile", "vm", "--apply")
        self.assertTrue((self.home / ".config/hypr/hyprland.lua").is_file())
        self.assertFalse(self.monitor.exists())

del BaseDeploymentTests
