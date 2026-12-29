"""Validate the native contract and reserved global shortcut chords."""
import json
import re
from resolve import require, table

MODS = {"SUPER", "ALT", "SHIFT", "CTRL"}
ALIASES = {"CONTROL": "CTRL", "MOD1": "ALT", "MOD4": "SUPER", "META": "SUPER"}
SPECIAL = set("RETURN TAB SPACE LEFT RIGHT UP DOWN PERIOD SLASH PRINT DELETE CAPS_LOCK SUPER_L SUPER_R ALT_L ALT_R ESCAPE BACKSPACE HOME END PAGE_UP PAGE_DOWN INSERT MOUSE_UP MOUSE_DOWN XF86AUDIORAISEVOLUME XF86AUDIOLOWERVOLUME XF86AUDIOMUTE XF86AUDIOMICMUTE XF86LAUNCH6 XF86MONBRIGHTNESSUP XF86MONBRIGHTNESSDOWN XF86AUDIOPLAY XF86AUDIOPAUSE XF86AUDIONEXT XF86AUDIOPREV XF86POWEROFF".split())
NATIVE = set("""terminal file_manager browser close close_alt force_close fullscreen maximize floating flip_split drag drag_resize previous_workspace next_workspace previous_workspace_wheel next_workspace_wheel scratchpad scratchpad_send volume_up volume_down mute mute_mic mute_mic_acer brightness_up brightness_down display_power exit minimizeWindow restoreWindow layout playPause playPause_alt nextTrack previousTrack""".split())
NATIVE |= {f"{action}_{direction}" for action in ("focus", "move", "resize") for direction in ("left", "right", "up", "down")}
NATIVE |= {f"{action}_{direction}" for action in ("monitor_focus", "monitor_move", "monitor_swap") for direction in ("left", "right")}
NATIVE |= {f"{action}_{i}" for action in ("workspace", "send_follow", "send_stay") for i in range(1, 11)}


def chord(key):
    require(isinstance(key, str), "Shortcut key must be a string")
    if key == "":
        return ""
    parts = [part.strip().upper() for part in key.split("+")]
    mods = [ALIASES.get(p, p) for p in parts[:-1]]
    require(all(p in MODS for p in mods) and len(mods) == len(set(mods)), f"Invalid shortcut modifiers: {key}")
    k = parts[-1]
    require(k in SPECIAL or re.fullmatch(r"[A-Z0-9]|F(?:[1-9]|[12][0-9]|3[0-5])|MOUSE:27[2-9]", k),
            f"Unsupported shortcut key: {key}")
    return "+".join(sorted(mods) + [k])


def unique_pairs(pairs):
    result = {}
    for k, v in pairs:
        require(k not in result, f"Duplicate JSON key: {k}")
        result[k] = v
    return result


def validate(content):
    data = table(json.loads(content, object_pairs_hook=unique_pairs),
                 {"version", "note", "native", "shortcuts", "contextBindings", "layouts"}, "shortcut registry")
    require(type(data["version"]) is int and data["version"] == 1, "Unsupported shortcut registry version")
    require(isinstance(data["note"], str), "Invalid shortcut note")
    layouts = data["layouts"]
    require(isinstance(layouts, list) and layouts and all(x in ("dwindle", "master", "scrolling") for x in layouts)
            and len(set(layouts)) == len(layouts), "Invalid layout cycle")
    native = table(data["native"], NATIVE, "native shortcut IDs")
    entries = []
    for name, entry in native.items():
        table(entry, {"key", "description"}, name)
        require(isinstance(entry["description"], str) and entry["description"].strip(), f"Invalid description: {name}")
        entries.append((name, entry["key"]))
    require(isinstance(data["shortcuts"], list), "Invalid reserved shortcuts")
    for entry in data["shortcuts"]:
        table(entry, {"action", "key", "trigger"}, "reserved shortcut", {"action", "key"})
        require(isinstance(entry["action"], str) and entry["action"].strip(), "Invalid reserved action")
        require(entry.get("trigger") in (None, "tap", "holdAlt", "release", "passthrough"), "Invalid reserved trigger")
        entries.append((entry["action"], entry["key"]))
    seen = {}
    for name, key in entries:
        normalized = chord(key)
        if normalized:
            require(normalized not in seen, f"Conflicting shortcut: {key}")
            seen[normalized] = name
    require(isinstance(data["contextBindings"], list), "Invalid contextual bindings")
    for entry in data["contextBindings"]:
        table(entry, {"keys", "when", "action"}, "contextual binding")
        require(isinstance(entry["keys"], list) and entry["keys"] and all(isinstance(k,str) and k for k in entry["keys"])
                and all(isinstance(entry[k], str) and entry[k] for k in ("when","action")), "Invalid contextual binding")
    return data
