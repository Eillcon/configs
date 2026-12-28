"""Umbriel 1.1 configuration adapter for the isolated VM trial."""
import json
from pathlib import Path
import shlex
from string import Template
import tomllib

from generate import component, values

ROOT = Path(__file__).resolve().parents[2]


def foot_config(appearance):
    tokens = values(appearance, "foot")
    tokens["footBlur"] = "yes" if (tokens["blurEnabled"] and
        component(appearance, "umbriel")["style"]["blurEnabled"] and
        tokens["backgroundOpacity"] < 1) else "no"
    return "\n".join(Template((ROOT / "apps/foot" / name).read_text()).substitute(tokens)
                     for name in ("foot.ini", "theme.ini.template"))


def keybindings(registry, terminal):
    # Keep all original chords in shortcuts.json. A native action's absence is
    # intentional: unsupported/unaccepted shortcuts are documented in README.
    native = {
        "terminal": f"spawn {terminal} zsh",
        "file_manager": f"spawn {terminal} yazi",
        "browser": "spawn brave",
        "close": "window-close", "close_alt": "window-close", "force_close": "window-kill",
        "fullscreen": "window-toggle-fullscreen", "maximize": "window-toggle-maximize",
        "floating": "window-toggle-floating", "flip_split": "layout-toggle-split",
        "previous_workspace": "workspace-previous", "next_workspace": "workspace-next",
        "previous_workspace_wheel": "workspace-previous", "next_workspace_wheel": "workspace-next",
        "scratchpad": "scratchpad-toggle", "scratchpad_send": "window-move-to-scratchpad",
        "exit": "session-quit", "minimizeWindow": "window-minimize",
        "restoreWindow": "window-restore-minimized",
        "layout": "workspace-set-layout toggle " + " ".join(registry["layouts"] + ["stacking"]),
    }
    for name, ipc in {
        "volume_up": "volume-up", "volume_down": "volume-down", "mute": "volume-mute",
        "mute_mic": "mic-mute", "mute_mic_acer": "mic-mute",
        "brightness_up": "brightness-up", "brightness_down": "brightness-down",
        "playPause": "media toggle", "playPause_alt": "media toggle",
        "nextTrack": "media next", "previousTrack": "media previous",
    }.items():
        native[name] = "spawn noctalia msg " + ipc
    for direction in ("left", "right", "up", "down"):
        native["focus_" + direction] = "window-focus-" + direction
        native["move_" + direction] = "window-move-" + direction
        axis = "width" if direction in ("left", "right") else "height"
        native["resize_" + direction] = f"window-modify-{axis}-{direction} 0.05"
    for direction in ("left", "right"):
        native["monitor_focus_" + direction] = "output-focus-" + direction
        native["monitor_move_" + direction] = "window-move-to-output-" + direction
        native["monitor_swap_" + direction] = "workspace-swap-active-output-" + direction
    for i in range(1, 11):
        native[f"workspace_{i}"] = f"workspace-switch {i}"
        native[f"send_follow_{i}"] = f"window-move-to-workspace {i}"
        native[f"send_stay_{i}"] = f"window-move-to-workspace-silent {i}"
    shell = {
        "launcher": "spawn noctalia msg panel-toggle launcher",
        "overview": "overview-toggle",
        "windowOverview": "spawn noctalia msg window-switcher hold",
        "overviewClose": "spawn noctalia msg window-switcher close",
        "workspaceUp": "workspace-previous", "workspaceDown": "workspace-next",
        "settings": "spawn noctalia msg settings-toggle",
        "appearance": "spawn noctalia msg settings-toggle appearance",
        "notifications": "spawn noctalia msg panel-toggle control-center notifications",
        "keys": "cheatsheet-toggle", "cheatsheetWindow": "cheatsheet-toggle",
        "capture": "spawn noctalia msg screenshot-region",
    }

    def chord(key):
        parts = key.split(" + ")
        aliases = {"SUPER": "Super", "ALT": "Alt", "SHIFT": "Shift", "CTRL": "Ctrl",
                   "SUPER_L": "Mod", "mouse_up": "WheelUp", "mouse_down": "WheelDown"}
        return "+".join(aliases.get(p, p) for p in parts)

    binds = {}
    def add(key, action):
        if key:
            name = chord(key)
            if name in binds:
                raise ValueError(f"Duplicate shortcut: {name}")
            binds[name] = action
    for name, action in native.items():
        add(registry["native"][name]["key"], action)
    for item in registry["shortcuts"]:
        if item["action"] in shell:
            add(item["key"], shell[item["action"]])
    # Explicit trial-only substitutes for a modifier chord and reverse switcher.
    add("SUPER + Space", shell["launcher"])
    add("SUPER + comma", "spawn noctalia msg panel-toggle control-center")
    add("ALT + SHIFT + Tab", "spawn noctalia msg window-switcher hold reverse")
    return binds


def render_umbriel(appearance, connector, output):
    if not connector or any(ord(c) < 32 for c in connector):
        raise ValueError("Expected a connected DRM output name")
    s = component(appearance, "umbriel")["style"]
    c = component(appearance, "umbriel")["colors"]
    registry = json.loads((ROOT / "linux/shortcuts.json").read_text())
    q = json.dumps
    b = lambda v: str(v).lower()
    terminal = "foot -c " + shlex.quote(str(output / "foot.ini"))
    # Umbriel gap already applies at the outer edge; struts add only the difference.
    strut = s["gapOuter"] - s["gapInner"]
    cfg = f'''# Generated disposable VM profile from the existing appearance resolver.
[general]
mod_key = "Super"
autostart = ["noctalia", {q(terminal + " zsh")}]

[output.{q(connector)}]
workspaces = {q([str(i) for i in range(1, 11)])}

[layout]
mode = "dwindle"
gap = {s["gapInner"]}

[layout.struts]
top = {strut}
bottom = {strut}
left = {strut}
right = {strut}

[appearance]
border_width = {s["borderWidth"]}
corner_radius = {s["windowRadius"]}

[appearance.title_bar]
mode = "off"

[appearance.blur]
enabled = {b(s["blurEnabled"])}
client_requests = true
optimized = true
passes = {min(8, s["blurPasses"])}
radius = {s["blurSize"]}

[appearance.shadow]
enabled = {b(s["shadowEnabled"])}

[animation]
enabled = {b(s["animationMs"] > 0)}
duration_ms = {max(1, s["animationMs"])}
curve = "easeout"

[animation.layers]
enabled = false

[colors]
background = {q(c["background"])}
text_primary = {q(c["text"])}
text_muted = {q(c["textMuted"])}
accent_primary = {q(c["accent"])}
accent_secondary = {q(c["blue"])}
warning = {q(c["yellow"])}
error = {q(c["red"])}

[colors.border]
focused = {q(c["accent"])}
unfocused = {q(c["border"])}

[[window_rule]]
blur = {b(s["blurEnabled"])}
blur_optimized = true

[[window_rule]]
match.is_focused = true
opacity = {float(s["windowOpacity"])}

[[window_rule]]
match.is_focused = false
opacity = {float(s["inactiveWindowOpacity"])}

[[window_rule]]
match.app_id = "^dev.noctalia.Noctalia$"
default_floating = true
default_floating_size = {{ width = 0.80, height = 0.85 }}

[[layer_rule]]
match.namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd)$"
blur = {b(s["blurEnabled"])}
blur_ignore_alpha = 0.6
blur_optimized = false

[keybinds]
'''
    for key, action in keybindings(registry, terminal).items():
        # Only incremental adjustments repeat. Avoid spawning repeated terminals,
        # screenshots, closing successive windows or flipping toggles on hold.
        repeat = action.startswith(("window-focus-", "window-move-", "window-modify-")) and "workspace" not in action
        repeat = repeat or action.startswith(("spawn noctalia msg volume-up", "spawn noctalia msg volume-down",
                                              "spawn noctalia msg brightness-up", "spawn noctalia msg brightness-down"))
        cfg += f"{q(key)} = {{ action = {q(action)}, repeat = {b(repeat)} }}\n"
    tomllib.loads(cfg)
    return cfg
