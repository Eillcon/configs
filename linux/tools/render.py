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
from appearance.generate import component, values, resolve_appearance, wallpapers, catalog


def render(root, owner, source, target, kind, content, plan):
    text = content.decode("utf-8")
    if kind == "quickshell_shell":
        require(owner == "quickshell" and target == ".config/quickshell/personal/shell.qml", "Unexpected shell renderer target")
        icon_theme = component(plan["appearance"], "quickshell")["style"]["iconTheme"] if "quickshell" in plan["appearance"]["components"] else plan["appearance"]["style"]["iconTheme"]
        return (f"//@ pragma IconTheme {icon_theme}\n" + text).encode()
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
        tokens["selectedShell"] = plan["launch_argv"]["shell"][0]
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
        from settings.metadata import appearance_metadata
        from settings.desktop import load as desktop_settings, FIELDS
        panel = plan["appearance"]["panel"]
        theme_catalog = {name: resolve_appearance(root, name) for name in catalog(root, "themes", ".json")}
        data = {"appearance": plan["appearance"],
                "shortcuts": validate(regular_source(root, "linux/shortcuts.json").read_bytes()),
                "applications": plan["applications"], "roles": plan["roles"],
                "launchArgv": plan["launch_argv"], "profile": plan["profile"], "panel": panel,
                "settingsMetadata": appearance_metadata(), "desktop": desktop_settings(root), "desktopMetadata": [field for field in FIELDS if field["key"] != "workspaceAppearance"]}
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
            elif key == "panel":
                lines.append("    readonly property var panel: appearance.panel")
            elif key == "appearance":
                lines.append(f"    readonly property var baseAppearance: ({json.dumps(value, ensure_ascii=True)})")
                lines.append("    readonly property var appearance: previewAppearance || baseAppearance")
            else:
                lines.append(f"    readonly property var {key}: ({json.dumps(value, ensure_ascii=True)})")
        lines += [f'    readonly property var themeCatalog: ({json.dumps(theme_catalog, ensure_ascii=True)})', '    property var previewAppearance: null', '    function componentStyle(name: string): var {',
                  '        return appearance.components[name] || {variant: "default", style: appearance.style, colors: appearance.colors}',
                  '    }', '}']
        revision.update('\n'.join(lines).encode())
        lines.insert(-1, f'    readonly property string revision: "{revision.hexdigest()}"')
        return ("\n".join(lines) + "\n").encode()
    if kind == "active_appearance":
        require(owner == "appearance" and target == ".config/personal-desktop/appearance/active.json",
                "Unexpected active appearance target")
        return (json.dumps(plan["appearance"], indent=2, sort_keys=True) + "\n").encode()
    allowed = {f"hypr_{n}": f".config/hypr/{n}.lua" for n in ("monitors","appearance","programs","shortcuts","desktop")}
    allowed["hypr_registry"] = ".config/personal-desktop/shortcuts.json"
    require(owner == plan["system"]["compositor"] == "hyprland" and allowed.get(kind) == target,
            "Unexpected compositor renderer")
    if kind == "hypr_desktop":
        from settings.desktop import load as desktop_settings
        return ("-- Generated from desktop settings.\nreturn " + lua(desktop_settings(root)) + "\n").encode()
    if kind == "hypr_monitors":
        return regular_source(root, plan["monitors"]).read_bytes()
    if kind in ("hypr_registry", "hypr_shortcuts"):
        raw = regular_source(root, "linux/shortcuts.json").read_bytes()
        data = validate(raw)
        if kind == "hypr_registry":
            return raw
        value = {"native": {k: v["key"] for k,v in data["native"].items()}, "layouts": data["layouts"], "shortcuts": [entry for entry in data["shortcuts"] if entry["action"] in ("capture", "appearance", "record", "launcher", "clipboard", "session", "keys", "overview", "settings", "notifications")]}
    elif kind == "hypr_programs":
        value = {k: shlex.join(v) for k,v in plan["launch_argv"].items()}
        for role in ("terminal", "editor", "browser", "file_manager", "shell"):
            value[role+"_command"] = plan["applications"][plan["roles"][role]]["command"]
    else:
        style = component(plan["appearance"], "hyprland")
        value = {**style["style"], **style["colors"],
                 "panelBlurEnabled": all(component(plan["appearance"], name)["style"]["blurEnabled"]
                                         for name in ("hyprland", "panel", "island"))}
    return ("-- Generated from repository sources; do not edit.\nreturn " + lua(value) + "\n").encode()
