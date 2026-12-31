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
    if kind == "starship_theme":
        require(owner == "starship" and target == ".config/starship.toml", "Unexpected Starship renderer target")
        from appearance.generate import prompt_palette, prompt_slots
        tokens = values(plan["appearance"], owner)
        # Foot renders indexed cells so an OSC palette update recolours even
        # an idle prompt. Other selected terminals retain exact RGB fallback.
        indexed = plan.get("roles", {}).get("terminal") == "foot"
        slots = prompt_slots(plan["appearance"])
        palette = list(slots)[:8] if indexed else prompt_palette(plan["appearance"])
        args = " ".join(json.dumps(str(color)) for color in palette)
        accent = str(next(iter(slots))) if indexed else tokens["accent"]
        error = str(list(slots)[-1]) if indexed else tokens["red"]
        return (text.replace("@PALETTE@", args).replace("@ACCENT@", accent)
                .replace("@ERROR@", error)).encode()
    if kind == "foot_base":
        require(owner == "foot" and target == ".config/foot/foot.ini", "Unexpected Foot renderer target")
        from targets import regular_source
        from appearance.generate import prompt_slots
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
                Template(template).substitute(tokens) + "\n" +
                "\n".join(f"{index}={color[1:]}" for index, color in prompt_slots(plan["appearance"]).items()) + "\n").encode()
    if kind in ("yazi_theme", "zed_theme"):
        expected = {"yazi_theme": ("yazi", ".config/yazi/theme.toml"),
                    "zed_theme": ("zed", ".config/zed/themes/personal-desktop.json")}
        require(expected[kind] == (owner, target), "Unexpected application theme target")
        tokens = values(plan["appearance"], owner)
        if owner == "yazi":
            # ANSI remains the live default; use exact RGB when Yazi intentionally
            # differs from the terminal palette.
            foot = values(plan["appearance"], "foot")
            for key, ansi, value in (("yaziAccent","cyan","accent"),("yaziBackground","black","background"),
                                     ("yaziText","white","text"),("yaziMuted","gray","textMuted"),
                                     ("yaziDarkGray","darkgray","textMuted"),("yaziRed","red","red"),
                                     ("yaziGreen","green","green"),("yaziYellow","yellow","yellow"),
                                     ("yaziBlue","blue","blue")):
                tokens[key] = ansi if tokens[value] == foot[value] else tokens[value]
            tokens["yaziMagenta"] = "magenta" if tokens["regular5"] == foot["regular5"] else "#" + tokens["regular5"]
        return Template(text).substitute(tokens).encode()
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
        code_revision = hashlib.sha256(json.dumps({k:data[k] for k in ("profile","settingsMetadata","desktopMetadata")},sort_keys=True).encode())
        code_revision.update(regular_source(root,"linux/tools/render.py").read_bytes())
        native_revision = hashlib.sha256(json.dumps({k:data[k] for k in ("desktop","shortcuts","roles","launchArgv")},sort_keys=True).encode())
        native_folder=root/"linux/hyprland"
        native_manifest=read(regular_source(native_folder,"deploy.toml"))
        for source in sorted(native_manifest["files"]):
            native_revision.update(source.encode()+b"\0"+regular_source(native_folder,source).read_bytes()+b"\0")
        native_revision.update(regular_source(root,plan["monitors"]).read_bytes())
        folder = root / "linux/quickshell"
        manifest = read(regular_source(folder, "deploy.toml"))
        for path in sorted(manifest["files"]):
            payload=path.encode() + b"\0" + regular_source(folder, path).read_bytes() + b"\0"
            revision.update(payload)
            code_revision.update(payload)
        lines = ["pragma Singleton", "import QtQuick", "", "QtObject {"]
        for key, value in data.items():
            if key == "profile":
                lines.append(f"    readonly property string profile: {json.dumps(value)}")
            elif key == "panel":
                lines.append("    readonly property var panel: appearance.panel")
            elif key == "appearance":
                lines.append(f"    readonly property var baseAppearance: ({json.dumps(value, ensure_ascii=True)})")
                lines.append("    property var committedAppearance: baseAppearance")
                lines.append("    readonly property var appearance: previewAppearance || committedAppearance")
            else:
                qualifier = "" if key in ("shortcuts","applications","roles","launchArgv","desktop") else "readonly "
                lines.append(f"    {qualifier}property var {key}: ({json.dumps(value, ensure_ascii=True)})")
        lines += [f'    property var themeCatalog: ({json.dumps(theme_catalog, ensure_ascii=True)})', '    property var previewAppearance: null', '    function componentStyle(name: string): var {',
                  '        return appearance.components[name] || {variant: "default", style: appearance.style, colors: appearance.colors}',
                  '    }',
                  '    function styleOverride(name: string, key: string): bool {',
                  '        return !!appearance.overrides?.components?.[name]?.style?.includes(key) || !!appearance.overrides?.style?.includes(key)',
                  '    }',
                  '    function panelStyleOverride(name: string, key: string, panelKey: string): bool {',
                  '        return !!appearance.overrides?.components?.[name]?.style?.includes(key) || (!appearance.overrides?.panel?.includes(panelKey) && !!appearance.overrides?.style?.includes(key))',
                  '    }', '}']
        revision.update('\n'.join(lines).encode())
        revision.update(code_revision.digest()+native_revision.digest())
        lines.insert(-1, f'    readonly property string revision: "{revision.hexdigest()}"')
        lines.insert(-1, f'    readonly property string codeRevision: "{code_revision.hexdigest()}"')
        lines.insert(-1, f'    readonly property string nativeRevision: "{native_revision.hexdigest()}"')
        lines.insert(-1, '    property string runtimeRevision: revision')
        lines.insert(-1, '    property string runtimeNativeRevision: nativeRevision')
        return ("\n".join(lines) + "\n").encode()
    if kind == "active_appearance":
        require(owner == "appearance" and target == ".config/personal-desktop/appearance/active.json",
                "Unexpected active appearance target")
        return (json.dumps(plan["appearance"], indent=2, sort_keys=True) + "\n").encode()
    allowed = {f"hypr_{n}": f".config/hypr/{n}.lua" for n in ("monitors","appearance","programs","shortcuts","desktop")}
    if kind == "hypr_lock":
        require(owner == "hyprland" and target == ".config/hypr/hyprlock.conf", "Unexpected lock renderer target")
        t = values(plan["appearance"], "lock")
        return (f"""# Generated from active appearance.
general {{
    hide_cursor = false
}}
animations {{
    enabled = false
}}
background {{
    monitor =
    path = ~/{plan['appearance']['wallpaper']}
    color = rgba({t['backgroundHex']}ff)
    blur_passes = 0
    brightness = 0.75
}}
input-field {{
    monitor =
    size = 280, 52
    position = 0, -90
    halign = center
    valign = center
    placeholder_text = Password
    inner_color = rgba({t['surfaceHex']}ff)
    outer_color = rgba({t['accentHex']}ff)
    font_color = rgba({t['textHex']}ff)
    fail_color = rgba({t['redHex']}ff)
    rounding = -1
    outline_thickness = {t['borderWidth']}
    font_family = {t['fontFamily']}
}}
label {{
    monitor =
    text = $TIME
    font_size = 96
    font_family = {t['fontFamily']}
    color = rgba({t['textHex']}ff)
    shadow_passes = 1
    shadow_size = 2
    shadow_color = rgba(00000088)
    shadow_boost = 1.0
    position = 0, 100
    halign = center
    valign = center
}}
label {{
    monitor =
    text = cmd[update:60000] date '+%A, %d %B'
    font_size = 30
    font_family = {t['fontFamily']}
    color = rgba({t['textHex']}ff)
    shadow_passes = 1
    shadow_size = 2
    shadow_color = rgba(00000088)
    shadow_boost = 1.0
    position = 0, 15
    halign = center
    valign = center
}}
label {{
    monitor =
    text = cmd[update:2000] sh -c 'playerctl metadata xesam:title 2>/dev/null | cut -c1-70; printf "\\\\302\\\\240"'
    font_size = 24
    font_family = {t['fontFamily']}
    color = rgba({t['textHex']}ff)
    position = 0, -175
    halign = center
    valign = center
}}
label {{
    monitor =
    text = cmd[update:2000] sh -c 'playerctl metadata xesam:artist 2>/dev/null | cut -c1-70; printf "\\\\302\\\\240"'
    font_size = 18
    font_family = {t['fontFamily']}
    color = rgba({t['textMutedHex']}ff)
    position = 0, -210
    halign = center
    valign = center
}}
label {{
    monitor =
    text = 󰒮
    font_size = 30
    font_family = {t['fontMono']}
    color = rgba({t['textHex']}ff)
    position = -65, -260
    halign = center
    valign = center
    onclick = playerctl previous
}}
label {{
    monitor =
    text = cmd[update:500] sh -c 'if [ "$(playerctl status 2>/dev/null)" = Playing ]; then printf "󰏤"; else printf "󰐊"; fi'
    font_size = 30
    font_family = {t['fontMono']}
    color = rgba({t['textHex']}ff)
    position = 0, -260
    halign = center
    valign = center
    onclick = playerctl play-pause
}}
label {{
    monitor =
    text = 󰒭
    font_size = 30
    font_family = {t['fontMono']}
    color = rgba({t['textHex']}ff)
    position = 65, -260
    halign = center
    valign = center
    onclick = playerctl next
}}
""").encode()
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
        value = {"native": {k: v["key"] for k,v in data["native"].items()}, "layouts": data["layouts"], "shortcuts": [entry for entry in data["shortcuts"] if entry["action"] in ("capture", "appearance", "record", "launcher", "clipboard", "session", "keys", "overview", "settings", "notifications", "lock", "controls")]}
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
