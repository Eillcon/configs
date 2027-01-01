"""Personal profile inheritance, independent of wallpaper and deployment."""
import json
import os
from pathlib import Path
import tempfile
from generate import DEFAULT_COLORS, validate_colors, validate_style

BASE = Path(__file__).parent / "profiles"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "quickshell" / "profile-overrides.json"

def read(path):
    return json.loads(path.read_text())

def overrides():
    return read(STATE) if STATE.exists() else {}

def resolve(theme, edits=None):
    if theme not in ("f40", "iss", "pantheon"):
        raise ValueError("Unknown personal theme")
    profile = read(BASE / "themes" / (theme + ".json"))
    preset_id = profile.get("preset", "minimal")
    preset = read(BASE / "presets" / (preset_id + ".json"))
    data = overrides() if edits is None else edits
    p = data.get("preset:" + preset_id, {})
    t = data.get("theme:" + theme, {})
    colors = validate_colors({**DEFAULT_COLORS, **preset.get("colors", {}), **p.get("colors", {}),
                              **profile.get("colors", {}), **t.get("colors", {})})
    style = validate_style({**read(BASE / "style.json"), **preset.get("style", {}), **p.get("style", {}),
                            **profile.get("style", {}), **t.get("style", {})})
    return {"id": theme, "name": profile["name"], "preset": preset_id, "colors": colors, "style": style,
            "components": {}, "edits": data}

def save(theme, data):
    if not isinstance(data, dict):
        raise ValueError("Invalid overrides")
    for key, value in data.items():
        if key not in ("preset:minimal", "theme:f40", "theme:iss", "theme:pantheon") or not isinstance(value, dict) or set(value) - {"colors", "style"}:
            raise ValueError("Invalid override scope")
        validate_colors(value.get("colors", {}), partial=True)
        validate_style(value.get("style", {}), partial=True)
    result = resolve(theme, data)
    STATE.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=STATE.parent, delete=False) as f:
        json.dump(data, f, indent=2)
        name = f.name
    os.replace(name, STATE)
    return result
