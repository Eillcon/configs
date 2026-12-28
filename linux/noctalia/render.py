"""Generate a disposable Noctalia v5 profile from the existing appearance resolver."""
import argparse
import json
from pathlib import Path
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux" / "appearance"))
from generate import component, resolve_appearance, values, contrast

def render(appearance, native_wallpaper=False):
    s = component(appearance, "panel")["style"]
    c = component(appearance, "panel")["colors"]
    panel = appearance["panel"]
    q = json.dumps
    b = lambda value: str(value).lower()
    # Keep a single foreground/background relationship and the existing app ANSI colours.
    def fg(bg):
        return max((c["text"], c["background"]), key=lambda color: contrast(color, bg))
    role = {
        "primary": c["accent"], "on_primary": c["accentText"],
        "secondary": c["blue"], "on_secondary": fg(c["blue"]),
        "tertiary": c["yellow"], "on_tertiary": fg(c["yellow"]),
        "error": c["red"], "on_error": fg(c["red"]),
        "surface": c["background"], "on_surface": c["text"],
        "surface_container": c["surface"], "on_surface_variant": c["textMuted"],
        "outline_variant": c["border"], "hover": c["surfaceHover"], "on_hover": c["text"],
    }
    v = values(appearance, "foot")
    names = "black red green yellow blue magenta cyan white".split()
    role["terminal"] = {"background": v["background"], "foreground": v["text"],
        "cursor": v["text"], "cursor_text": v["background"],
        "selection_bg": v["accent"], "selection_fg": v["accentText"],
        **{mode: {key: "#" + v[f"{prefix}{i}"] for i, key in enumerate(names)}
           for mode, prefix in (("normal", "regular"), ("bright", "bright"))}}
    palette = {"version": 2, "base": "Personal", "dark": role}
    wallpaper_path = ROOT / "linux/appearance/wallpapers" / (appearance["wallpaperId"] + ".webp")
    # First visual approximation: one inset notch, grouped capsules, no external templates.
    # Native integer radius, not a floating value. Keep min height for native widget fit.
    cfg = f'''# Generated preview; edit linux/appearance, not this file.
[shell]
font_family = {q(s["fontFamily"])}
offline_mode = true
telemetry_enabled = false
polkit_agent = false
clipboard_enabled = false
panel_anchor_bar = "island"

[bar]
order = ["island"]
[bar.island]
position = "top"
margin_ends = "25%"
margin_edge = 0
thickness = {max(32, min(80, panel["height"]))}
padding = {min(16, s["padding"])}
widget_spacing = {min(16, panel["spacing"])}
radius = {min(48, s["radius"])}
radius_top_left = {min(48, panel["notchRadius"])}
radius_top_right = {min(48, panel["notchRadius"])}
concave_edge_corners = true
background_opacity = {panel["opacity"]}
compositor_blur = {b(s["blurEnabled"])}
border_width = {float(min(8, s["borderWidth"]))}
shadow = {b(s["shadowEnabled"])}
contact_shadow = false
layer = "top"
reserve_space = true
start = ["launcher", "group:work"]
center = ["clock"]
end = ["group:status", "notifications", "control-center"]

[[bar.island.capsule_group]]
id = "work"
members = ["workspaces"]
fill = "surface_container"
radius = {float(min(48, s["radius"]))}
opacity = {s["backgroundOpacity"]}
padding = 4.0

[[bar.island.capsule_group]]
id = "status"
members = ["network", "bluetooth", "volume", "tray"]
fill = "surface_container"
radius = {float(min(48, s["radius"]))}
opacity = {s["backgroundOpacity"]}
padding = 4.0
accordion = true
accordion_direction = "start"
accordion_duration = {min(1000, s["animationMs"])}

[widget.workspaces]
style = "focus_hint"
show_labels = true
show_icons = true
hide_when_empty = false

[widget.clock]
format = "{{:%H:%M}}"

[dock]
enabled = false

[shell.panel]
launcher_placement = "floating"
launcher_position = "center"
control_center_placement = "attached"
control_center_position = "center"
transparency_mode = "glass"
borders = false
shadow = false

[shell.launcher]
layout = "simple"
categories = false
track_usage = false
fetch_exchange_rates = false

[theme]
mode = "dark"
source = "custom"
custom_palette = "personal"
sync_color_scheme = false

[theme.templates]
enable_builtin_templates = false
builtin_ids = []
enable_community_templates = false

[wallpaper]
enabled = {b(native_wallpaper)}
directory = {q(str(wallpaper_path.parent))}
transition_duration = 0
transition_on_startup = false

[wallpaper.default]
path = {q(str(wallpaper_path))}

[notification]
history_retention_hours = 1
position = "top_center"

[lockscreen]
enabled = false
lock_before_suspend = false

[plugins]
auto_update = "none"
'''
    tomllib.loads(cfg)
    return cfg, palette

def fresh_hyprland(appearance):
    """Small test-only compositor config; do not deploy over the normal config."""
    s = component(appearance, "hyprland")["style"]
    c = component(appearance, "hyprland")["colors"]
    b = lambda value: str(value).lower()
    return f"""-- Generated fresh-VM preview; normal compositor config remains untouched.
hl.monitor({{ output = "", mode = "preferred", position = "auto", scale = 1 }})
hl.config({{
    general = {{
        gaps_in = {s["gapInner"]}, gaps_out = {s["gapOuter"]}, border_size = {s["borderWidth"]},
        col = {{ active_border = "rgba({c["accent"][1:]}ff)", inactive_border = "rgba({c["border"][1:]}ff)" }},
        layout = "dwindle",
    }},
    decoration = {{
        rounding = {s["windowRadius"]},
        active_opacity = {s["windowOpacity"]}, inactive_opacity = {s["inactiveWindowOpacity"]},
        shadow = {{ enabled = {b(s["shadowEnabled"])} }},
        blur = {{ enabled = {b(s["blurEnabled"])}, size = {s["blurSize"]}, passes = {s["blurPasses"]} }},
    }},
    misc = {{ disable_hyprland_logo = true, force_default_wallpaper = -1 }},
}})
hl.layer_rule({{
    name = "noctalia-trial-no-anim",
    match = {{ namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$" }},
    no_anim = true,
}})
hl.layer_rule({{
    name = "noctalia-trial-blur",
    match = {{ namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$" }},
    blur = {b(s["blurEnabled"])}, ignore_alpha = 0.5, blur_popups = {b(s["blurEnabled"])},
}})
for i = 1, 10 do
    hl.workspace_rule({{ workspace = tostring(i), persistent = true }})
    local key = i == 10 and "0" or tostring(i)
    hl.bind("SUPER + " .. key, hl.dsp.focus({{ workspace = i, on_current_monitor = true }}))
    hl.bind("ALT + " .. key, hl.dsp.window.move({{ workspace = i, follow = true }}))
end
hl.bind("SUPER + Return", hl.dsp.exec_cmd("foot"))
hl.bind("SUPER + Space", hl.dsp.exec_cmd("noctalia msg panel-toggle launcher"))
hl.bind("SUPER + N", hl.dsp.exec_cmd("noctalia msg panel-toggle control-center notifications"))
hl.bind("SUPER + comma", hl.dsp.exec_cmd("noctalia msg settings-toggle"))
hl.bind("ALT + Q", hl.dsp.window.close())
hl.bind("SUPER + F", hl.dsp.window.fullscreen({{ mode = "fullscreen", action = "toggle" }}))
hl.bind("SUPER + SHIFT + E", hl.dsp.exit())
hl.on("hyprland.start", function()
    hl.exec_cmd("foot")
    hl.exec_cmd("noctalia")
end)
"""


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--theme", default="f40")
    p.add_argument("--palette", choices=("fixed", "wallpaper"), default="fixed")
    p.add_argument("--wallpaper")
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--fresh", action="store_true", help="Own the wallpaper and generate a test compositor config")
    args = p.parse_args()
    profile = resolve_appearance(ROOT, args.theme, args.palette, args.wallpaper)
    cfg, colors = render(profile, native_wallpaper=args.fresh)
    out = args.output
    # Only write a fresh directory, never overwrite a real config.
    out.mkdir(mode=0o700, parents=False, exist_ok=False)
    (out / "palettes").mkdir(mode=0o700)
    (out / "config.toml").write_text(cfg)
    (out / "palettes" / "personal.json").write_text(json.dumps(colors, indent=2) + "\n")
    if args.fresh:
        (out / "hyprland.lua").write_text(fresh_hyprland(profile))
    print(f"Generated {args.theme} ({args.palette}) → {out}")

if __name__ == "__main__":
    main()
