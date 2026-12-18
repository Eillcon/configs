"""Validate the shared key map before deploying any files."""
import json
import re

MODIFIERS = {"SUPER", "ALT", "SHIFT", "CTRL", "CONTROL", "MOD1", "MOD4", "META"}


def normalized_key(key):
    if not isinstance(key, str):
        raise ValueError("Shortcut key must be a string")
    if key == "":
        return ""
    parts = [part.strip().upper() for part in key.split("+")]
    if not all(parts) or not all(p in MODIFIERS for p in parts[:-1]):
        raise ValueError(f"Invalid shortcut: {key!r}")
    aliases = {"CONTROL": "CTRL", "MOD1": "ALT", "MOD4": "SUPER", "META": "SUPER"}
    mods = [aliases.get(p, p) for p in parts[:-1]]
    if len(mods) != len(set(mods)):
        raise ValueError(f"Duplicate modifier: {key!r}")
    return "+".join(sorted(mods) + [parts[-1]])


def load_shortcuts(root):
    data = json.loads((root / "linux/shortcuts.json").read_text())
    if data["version"] != 1:
        raise ValueError("Unsupported shortcut registry version")
    layouts = data["layouts"]
    supported = {"dwindle", "master", "scrolling"}
    if not isinstance(layouts, list) or not layouts or len(layouts) != len(set(layouts)) or set(layouts) - supported:
        raise ValueError("Invalid layout cycle")
    entries = []
    for name, entry in data["native"].items():
        if not re.fullmatch(r"[A-Za-z0-9_]+", name) or not isinstance(entry["description"], str):
            raise ValueError(f"Invalid native shortcut ID: {name}")
        entries.append((name, entry["key"]))
    for entry in data["shortcuts"]:
        entries.append((entry["action"], entry["key"]))
    seen = {}
    for name, key in entries:
        chord = normalized_key(key)
        if not chord:
            continue
        if chord in seen:
            raise ValueError(f"Conflicting shortcut {key}: {seen[chord]} and {name}")
        seen[chord] = name
    return data
