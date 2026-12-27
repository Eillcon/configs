"""Bounded rendering of selected terminal configuration sources.

Keep appearance values in the shared style source, not duplicated in the
Foot config. Generated output stays in the ephemeral Chezmoi source only.
"""
import json
import shlex
from string import Template

from resolve import require
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from appearance.generate import component, values, resolve_appearance, wallpapers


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
        from targets import regular_source
        template = regular_source(root, "apps/foot/theme.ini.template").read_text()
        tokens = values(plan["appearance"], owner)
        # Since Hyprland 0.56, clients using ext-background-effect-v1 must
        # request blur. Keep the request governed by both theme overrides.
        enabled = (tokens["blurEnabled"] and
                   component(plan["appearance"], "hyprland")["style"]["blurEnabled"] and
                   tokens["backgroundOpacity"] < 1)
        tokens["footBlur"] = "yes" if enabled else "no"
        return (Template(text).substitute(tokens) + "\n" +
                Template(template).substitute(tokens)).encode()
    if kind in ("yazi_theme", "zed_theme"):
        expected = {"yazi_theme": ("yazi", ".config/yazi/theme.toml"),
                    "zed_theme": ("zed", ".config/zed/themes/personal-desktop.json")}
        require(expected[kind] == (owner, target), "Unexpected application theme target")
        return Template(text).substitute(values(plan["appearance"], owner)).encode()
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
    if kind == "quickshell_settings":
        require(owner == "quickshell" and target == ".config/quickshell/personal/core/Settings.qml",
                "Unexpected Quickshell Settings renderer")
        from resolve import read
        import hashlib
        from appearance.generate import read_json
        panel = read_json(root, "linux/quickshell/panel.json")
        ranges = {"height": (18, 64), "sideMargin": (0, 24), "spacing": (0, 24), "clockSpacing": (0, 24),
                  "islandWidth": (120, 600), "notchRadius": (0, 20), "cornerRadius": (0, 32),
                  "clockFontPixels": (8, 32), "dateFontPixels": (8, 32),
                  "workspaceDot": (2, 12), "sideTopInset": (0, 12),
                  "workspaceActiveWidth": (6, 48), "workspaceSpacing": (0, 24),
                  "workspacePadding": (0, 40), "trayPadding": (0, 16)}
        require(isinstance(panel, dict) and set(panel) == set(ranges) | {"opacity", "clockFormat", "dateFormat"},
                "Invalid panel profile keys")
        for key, (low, high) in ranges.items():
            require(type(panel[key]) is int and low <= panel[key] <= high, f"Invalid panel {key}")
        require(panel["sideTopInset"] < panel["height"], "Invalid panel side height")
        require(panel["workspaceActiveWidth"] >= panel["workspaceDot"], "Invalid workspace active width")
        require(type(panel["opacity"]) in (int, float) and 0 < panel["opacity"] <= 1, "Invalid panel opacity")
        for key in ("clockFormat", "dateFormat"):
            require(isinstance(panel[key], str) and 0 < len(panel[key]) <= 32 and
                    all(32 <= ord(c) < 127 for c in panel[key]), f"Invalid panel {key}")
        data = {"appearance": plan["appearance"],
                "shortcuts": validate(regular_source(root, "linux/shortcuts.json").read_bytes()),
                "applications": plan["applications"], "roles": plan["roles"],
                "launchArgv": plan["launch_argv"], "profile": plan["profile"], "panel": panel}
        serialized = json.dumps(data, sort_keys=True, ensure_ascii=True)
        revision = hashlib.sha256(serialized.encode())
        folder = root / "linux/quickshell"
        manifest = read(regular_source(folder, "deploy.toml"))
        for path in sorted(manifest["files"]):
            revision.update(path.encode() + b"\0" + regular_source(folder, path).read_bytes() + b"\0")
        lines = ["pragma Singleton", "import QtQuick", "", "QtObject {"]
        for key, value in data.items():
            if key == "profile":
                lines.append(f"    readonly property string profile: {json.dumps(value)}")
            else:
                lines.append(f"    readonly property var {key}: ({json.dumps(value, ensure_ascii=True)})")
        lines += ['    function componentStyle(name: string): var {',
                  '        return appearance.components[name] || {variant: "default", style: appearance.style, colors: appearance.colors}',
                  '    }', '}']
        revision.update('\n'.join(lines).encode())
        lines.insert(-1, f'    readonly property string revision: "{revision.hexdigest()}"')
        return ("\n".join(lines) + "\n").encode()
    if kind == "active_appearance":
        require(owner == "appearance" and target == ".config/personal-desktop/appearance/active.json",
                "Unexpected active appearance target")
        return (json.dumps(plan["appearance"], indent=2, sort_keys=True) + "\n").encode()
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
        style = component(plan["appearance"], "hyprland")
        value = {**style["style"], **style["colors"],
                 "panelBlurEnabled": all(component(plan["appearance"], name)["style"]["blurEnabled"]
                                         for name in ("hyprland", "panel", "island"))}
    return ("-- Generated from repository sources; do not edit.\nreturn " + lua(value) + "\n").encode()
