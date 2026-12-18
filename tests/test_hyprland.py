"""Stage 5 deployment and Lua syntax checks."""
import ctypes
import ctypes.util
import json
import shutil
import subprocess
import unittest
from test_deploy import ROOT, DeploymentTests as BaseDeploymentTests

class HyprlandTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("luac"), "Lua compiler not installed")
    def test_lua_syntax(self):
        for path in (ROOT / "linux/hyprland").glob("*.lua"):
            subprocess.run(["luac", "-p", str(path)], check=True)


    def test_native_bindings(self):
        """Exercise real Lua with a mock Hyprland API, when Lua is available."""
        source = ("REPO_ROOT = " + json.dumps(str(ROOT)) + "\n"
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
        entries = json.loads((ROOT / "linux/quickshell/data/shortcuts.json").read_text())["shortcuts"]
        keys = [entry["key"].lower() for entry in entries]
        self.assertEqual(len(keys), len(set(keys)))
        mapping = {entry["key"].lower(): entry["action"] for entry in entries}
        self.assertEqual(mapping["super + t"], "appearance")
        self.assertEqual(mapping["alt + tab"], "windowOverview")
        self.assertEqual(mapping["super + shift + tab"], "layout")
        self.assertEqual(mapping["super + alt_l"], "controls")
        self.assertNotIn("super + space", mapping)
        removed = {"packages", "notes", "board", "pet", "widgets", "machines", "servers", "screentime"}
        self.assertFalse(removed.intersection(mapping.values()))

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
