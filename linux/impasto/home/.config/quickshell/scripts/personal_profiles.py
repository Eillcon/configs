"""Resolve editable personal profiles without modifying the repository or previews."""
import json
import os
from pathlib import Path
import tempfile
from generate import DEFAULT_COLORS, validate_colors, validate_style, validate_components, merge_components

BASE = Path(__file__).parent / "profiles"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "quickshell" / "profile-overrides.json"

def read(path):
    return json.loads(path.read_text())

def overrides():
    return read(STATE) if STATE.exists() else {}

def catalog(folder):
    return {p.stem: read(p) for p in (BASE / folder).glob("*.json")}

def validate_edits(data):
    if not isinstance(data, dict):
        raise ValueError("Invalid overrides")
    scopes = {"preset:" + i for i in catalog("presets")} | {"theme:" + i for i in catalog("themes")}
    for key, value in data.items():
        if key not in scopes or not isinstance(value, dict) or set(value) - {"colors", "style"}:
            raise ValueError("Invalid override scope")
        for group, validator in (("colors", validate_colors), ("style", validate_style)):
            fields = value.get(group, {})
            if not isinstance(fields, dict):
                raise ValueError("Invalid override group")
            # null explicitly removes a shipped override, so reset really inherits.
            validator({k: v for k, v in fields.items() if v is not None}, partial=True)
            for k in fields:
                if fields[k] is None:
                    validator({k: DEFAULT_COLORS.get(k, "#000000")} if group == "colors"
                              else {k: read(BASE / "style.json").get(k)}, partial=True)
    return data

def layer(source, edits, group):
    result = dict(source.get(group, {}))
    for key, value in edits.get(group, {}).items():
        if value is None:
            result.pop(key, None)
        else:
            result[key] = value
    return result

def resolve(theme, edits=None):
    themes = catalog("themes")
    if theme not in themes:
        raise ValueError("Unknown personal theme")
    profile = themes[theme]
    preset_id = profile.get("preset", "minimal")
    preset = catalog("presets")[preset_id]
    data = validate_edits(overrides() if edits is None else edits)
    p = data.get("preset:" + preset_id, {})
    t = data.get("theme:" + theme, {})
    preset_colors = validate_colors({**DEFAULT_COLORS, **layer(preset, p, "colors")})
    preset_style = validate_style({**read(BASE / "style.json"), **layer(preset, p, "style")})
    colors = validate_colors({**preset_colors, **layer(profile, t, "colors")})
    style = validate_style({**preset_style, **layer(profile, t, "style")})
    components = {}
    for name, entry in merge_components(validate_components(preset.get("components", {})),
                                         validate_components(profile.get("components", {}))).items():
        components[name] = {"variant": entry.get("variant", "default"),
                            "style": {**style, **entry.get("style", {})},
                            "colors": {**colors, **entry.get("colors", {})}}
    return {"id": theme, "name": profile["name"], "preset": preset_id,
            "colors": colors, "style": style, "components": components, "edits": data,
            "presetColors": preset_colors, "presetStyle": preset_style,
            "sourceTheme": profile, "sourcePreset": preset}

def save(theme, data):
    result = resolve(theme, data)
    STATE.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=STATE.parent, delete=False) as f:
        json.dump(data, f, indent=2)
        name = f.name
    os.replace(name, STATE)
    return result
