"""Generated configuration, syntax and mocked dispatcher tests; not live compositor."""
import ctypes
import ctypes.util
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
from targets import collect, stage
from resolve import resolve
from shortcuts import validate
from render import lua


class HyprlandTests(unittest.TestCase):
    def test_profiles(self):
        for profile in ("vm", "desktop", "laptop"):
            with self.subTest(profile=profile):
                plan = resolve(ROOT, profile)
                targets, _ = collect(ROOT, plan)
                self.assertEqual(targets[".config/hypr/monitors.lua"][1], (ROOT / plan["monitors"]).read_bytes())
                self.assertIn(b'["file_manager"] = "foot yazi"', targets[".config/hypr/programs.lua"][1])
                self.assertIn(b'["editor_command"] = "zeditor"', targets[".config/hypr/programs.lua"][1])
                self.assertNotIn(b'"autostart"', targets[".config/hypr/hyprland.lua"][1])
                self.assertEqual(targets[".config/personal-desktop/shortcuts.json"][1], (ROOT / "linux/shortcuts.json").read_bytes())

    def test_registry_invalid(self):
        original = (ROOT / "linux/shortcuts.json").read_bytes()
        for mode in ("missing", "unknown", "conflict", "badkey", "modifier", "layout"):
            raw = json.loads(original)
            if mode == "missing":
                del raw["native"]["terminal"]
            elif mode == "unknown":
                raw["native"]["unknown"] = {"key":"X", "description":"unknown"}
            elif mode == "conflict":
                raw["native"]["layout"]["key"] = "SHIFT + ALT + q"
            elif mode == "badkey":
                raw["native"]["layout"]["key"] = "SUPER + NOT_A_KEY"
            elif mode == "modifier":
                raw["native"]["layout"]["key"] = "SUPER + MOD4 + A"
            else:
                raw["layouts"] = ["invalid"]
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                validate(json.dumps(raw))
        raw = json.loads(original)
        raw["native"]["layout"]["key"] = ""
        self.assertEqual(validate(json.dumps(raw))["native"]["layout"]["key"], "")
        with self.assertRaisesRegex(ValueError, "Duplicate JSON"):
            validate(b'{"version":1,"version":1}')

    def test_lua_serialization(self):
        self.assertEqual(lua('a"b'), '"a\\"b"')
        with self.assertRaises(ValueError):
            lua("a\nb")

    def test_actual_lua_mocked_dispatchers(self):
        with tempfile.TemporaryDirectory() as d:
            directory = Path(d)
            targets, _ = collect(ROOT, resolve(ROOT, "vm"))
            stage(directory, targets)
            config = directory / "dot_config/hypr"
            source = "CONFIG_ROOT = " + lua(str(config)) + "\n"
            for p in config.glob("*.lua"):
                source += "assert(loadfile(" + lua(str(p)) + "))\n"
            source += (ROOT / "linux/tests/hyprland_bindings.lua").read_text()
            executable = shutil.which("lua") or shutil.which("lua5.4")
            if executable:
                subprocess.run([executable, "-"], input=source, text=True, check=True)
                return
            library = ctypes.util.find_library("lua5.4") or ctypes.util.find_library("lua")
            if not library:
                self.skipTest("No Lua runtime")
            lib = ctypes.CDLL(library)
            lib.luaL_newstate.restype = ctypes.c_void_p
            lib.luaL_openlibs.argtypes = [ctypes.c_void_p]
            lib.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
            lib.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ssize_t, ctypes.c_void_p]
            lib.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
            lib.lua_tolstring.restype = ctypes.c_char_p
            lib.lua_close.argtypes = [ctypes.c_void_p]
            state = lib.luaL_newstate()
            self.assertTrue(state)
            try:
                lib.luaL_openlibs(state)
                status = lib.luaL_loadstring(state, source.encode())
                if not status:
                    status = lib.lua_pcallk(state, 0, 0, 0, 0, None)
                self.assertEqual(status, 0, lib.lua_tolstring(state, -1, None) if status else "")
            finally:
                lib.lua_close(state)
