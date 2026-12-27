"""Bounded rendering of selected terminal configuration sources.

Keep appearance values in the shared style source, not duplicated in the
Foot config. Generated output stays in the ephemeral Chezmoi source only.
"""
import json
import shlex
from string import Template

from resolve import require


def render(root, owner, source, target, kind, content, plan):
    text = content.decode("utf-8")
    if kind == "zsh_roles":
        require(owner == plan["roles"]["shell"] and target == ".zshrc",
                "Role environment may only be rendered by the selected shell")
        roles = plan["roles"]
        apps = plan["applications"]
        prefix = ["# Generated from linux/selections.toml; edit the source, not this file.",
                  "desktop_editor=" + shlex.quote(apps[roles["editor"]]["command"]),
                  "desktop_terminal=" + shlex.quote(apps[roles["terminal"]]["command"])]
        for app in ("mise", "yazi", "starship"):
            prefix.append(f"desktop_{app}={int(app in plan['selected'])}")
        return ("\n".join(prefix) + "\n" + text).encode()
    if kind == "foot_base":
        require(owner == "foot" and target == ".config/foot/foot.ini", "Unexpected Foot renderer target")
        style = json.loads((root / "linux/appearance/style.json").read_text())
        font = style["fontMono"]
        size = style["terminalFontSize"]
        padding = style["padding"]
        require(isinstance(font, str) and font and all(c.isalnum() or c in " -_" for c in font),
                "Unsafe terminal font")
        require(type(size) is int and 6 <= size <= 72, "Invalid terminal font size")
        require(type(padding) is int and 0 <= padding <= 100, "Invalid terminal padding")
        return Template(text).substitute(fontMono=font, terminalFontSize=size, padding=padding).encode()
    raise ValueError(f"Unknown renderer: {kind} in {source}")


def lua(value):
    """Serialize only bounded scalar/table data, never executable Lua."""
    if type(value) is bool:
        return str(value).lower()
    if type(value) in (int, float):
        import math
        require(math.isfinite(value), "Non-finite Lua number")
        return str(value)
    if isinstance(value, str):
        require(all(ord(c) >= 32 for c in value), "Control character in Lua string")
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, list):
        return "{" + ", ".join(lua(v) for v in value) + "}"
    if isinstance(value, dict):
        return "{" + ", ".join("[" + lua(k) + "] = " + lua(v) for k,v in value.items()) + "}"
    raise ValueError("Invalid Lua data")


def generate(root, owner, target, kind, plan):
    from targets import regular_source
    from shortcuts import validate
    import re
    allowed = {f"hypr_{n}": f".config/hypr/{n}.lua" for n in ("monitors","appearance","programs","shortcuts")}
    allowed["hypr_registry"] = ".config/personal-desktop/shortcuts.json"
    require(owner == plan["system"]["compositor"] == "hyprland" and allowed.get(kind) == target,
            "Unexpected compositor renderer")
    if kind == "hypr_monitors":
        return regular_source(root, plan["monitors"]).read_bytes()
    if kind in ("hypr_registry", "hypr_shortcuts"):
        raw = regular_source(root, "linux/shortcuts.json").read_bytes()
        data = validate(raw)
        if kind == "hypr_registry":
            return raw
        value = {"native": {k: v["key"] for k,v in data["native"].items()}, "layouts": data["layouts"]}
    elif kind == "hypr_programs":
        value = {k: shlex.join(v) for k,v in plan["launch_argv"].items()}
        for role in ("terminal", "editor"):
            value[role+"_command"] = plan["applications"][plan["roles"][role]]["command"]
    else:
        value = json.loads(regular_source(root, "linux/appearance/style.json").read_bytes())
        colors = json.loads(regular_source(root, "linux/appearance/themes/f40.json").read_bytes())["colors"]
        for key in ("accent", "border"):
            require(isinstance(colors[key], str) and re.fullmatch(r"#[0-9A-Fa-f]{6}", colors[key]), "Invalid compositor colour")
        for key, bounds in {"gapInner":(0,100), "gapOuter":(0,100), "borderWidth":(0,20), "radius":(0,100), "blurSize":(1,100), "blurPasses":(1,10), "animationMs":(0,5000), "cursorSize":(1,128)}.items():
            require(type(value[key]) is int and bounds[0] <= value[key] <= bounds[1], f"Invalid style: {key}")
        for key in ("windowOpacity", "inactiveWindowOpacity"):
            require(type(value[key]) in (int,float) and 0 <= value[key] <= 1, f"Invalid style: {key}")
        for key in ("shadowEnabled","blurEnabled"):
            require(type(value[key]) is bool, f"Invalid style: {key}")
        require(isinstance(value["cursorTheme"], str) and value["cursorTheme"].strip(), "Invalid cursor theme")
        value = dict(value, **colors)
    return ("-- Generated from repository sources; do not edit.\nreturn " + lua(value) + "\n").encode()
