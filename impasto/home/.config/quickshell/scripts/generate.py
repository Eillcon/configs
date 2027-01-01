"""Resolve a palette and shared style, without writing to the user's home."""
import argparse
import colorsys
from functools import lru_cache
import json
import math
from pathlib import Path
import re
import shutil
from string import Template
import subprocess

ROOT = Path(__file__).resolve().parents[2]
MODES = ("fixed", "wallpaper")
COLORS = set("background surface surfaceHover border text textMuted accent accentHover accentText red green yellow blue".split())
# Independent baseline for empty presets/themes; existing complete palettes override it.
DEFAULT_COLORS = {
    "background": "#1c1e22", "surface": "#282b30", "surfaceHover": "#353941",
    "border": "#494e58", "text": "#e7e9ed", "textMuted": "#aab0bb",
    "accent": "#9bb8df", "accentHover": "#b1c9e9", "accentText": "#1c1e22",
    "red": "#e58b8b", "green": "#a6c795", "yellow": "#e1c484", "blue": "#9bb8df",
}
HEX = re.compile(r"#[0-9a-fA-F]{6}")
STYLE = {
    "fontFamily": str, "fontMono": str, "terminalFontSize": int, "padding": int,
    "radius": int, "windowRadius": int, "borderWidth": int, "gapInner": int, "gapOuter": int,
    "backgroundOpacity": float, "windowOpacity": float, "inactiveWindowOpacity": float,
    "refractionEnabled": bool, "blurEnabled": bool, "blurSize": int, "blurPasses": int, "shadowEnabled": bool,
    "animationMs": int, "cursorSize": int, "cursorTheme": str, "iconTheme": str,
    "promptGradient": str, "promptGradientStep": int,
}


def rgb(color):
    return tuple(int(color[i:i+2], 16) for i in (1, 3, 5))


def hexcolor(channels):
    return "#" + "".join(f"{round(channel):02x}" for channel in channels)


def mix(first, second, portion):
    return hexcolor(a*(1-portion)+b*portion for a, b in zip(rgb(first), rgb(second)))


def luminance(color):
    def linear(channel):
        v = channel / 255
        return v / 12.92 if v <= .04045 else ((v+.055)/1.055)**2.4
    return sum(x*y for x, y in zip(map(linear, rgb(color)), (.2126, .7152, .0722)))


def contrast(first, second):
    a, b = sorted((luminance(first), luminance(second)))
    return (b+.05)/(a+.05)


def readable(color, background, minimum=4.5):
    for step in range(21):
        candidate = mix(color, "#ffffff", step/20)
        if contrast(candidate, background) >= minimum:
            return candidate
    raise ValueError("Cannot produce readable wallpaper palette")


RANGES = {"terminalFontSize": (6, 72), "padding": (0, 100), "radius": (0, 100), "windowRadius": (0, 100),
          "borderWidth": (0, 20), "gapInner": (0, 100), "gapOuter": (0, 100),
          "blurSize": (1, 100), "blurPasses": (1, 10), "animationMs": (0, 5000),
          "cursorSize": (1, 128), "promptGradientStep": (0, 33)}
ID = re.compile(r"[a-z][a-z0-9-]{0,63}")
COMPONENTS = {"menu", "hyprland", "foot", "yazi", "zed", "panel", "dock", "island", "launcher",
              "notifications", "controls", "overview", "lock", "login", "capture", "tooltip", "hover", "calculator", "settings", "starship"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def identifier(value):
    require(isinstance(value, str) and ID.fullmatch(value), f"Invalid appearance ID: {value!r}")
    return value


def regular(root, path):
    current = root
    for part in Path(path).parts:
        require(part not in (".", "..", "/"), "Unsafe appearance path")
        current = current / part
        require(not current.is_symlink(), f"Symlink appearance source: {current}")
    require(current.is_file() and current.stat().st_nlink == 1, f"Invalid appearance source: {current}")
    return current


def unique_pairs(pairs):
    result = {}
    for k, v in pairs:
        require(k not in result, f"Duplicate appearance key: {k}")
        result[k] = v
    return result


def read_json(root, path):
    return json.loads(regular(root, path).read_bytes(), object_pairs_hook=unique_pairs)


def validate_style(style, partial=False):
    require(isinstance(style, dict) and set(style) <= set(STYLE)
            and (partial or set(style) == set(STYLE)), "Invalid style keys")
    for key, value in style.items():
        kind = STYLE[key]
        if kind is float:
            valid = type(value) in (float, int) and math.isfinite(value) and 0 < value <= 1
        elif kind is int:
            low, high = RANGES[key]
            valid = type(value) is int and low <= value <= high
        elif key == "promptGradient":
            valid = type(value) is str and value in ("foreground", "background", "light", "dark")
        elif kind is str:
            valid = type(value) is str and bool(re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}", value))
        else:
            valid = type(value) is bool
        require(valid, f"Invalid style token: {key}")
    return style


def validate_colors(colors, partial=False):
    require(isinstance(colors, dict) and set(colors) <= COLORS and (partial or set(colors) == COLORS)
            and all(isinstance(c, str) and HEX.fullmatch(c) for c in colors.values()), "Invalid palette")
    return {key: value.lower() for key, value in colors.items()}


def catalog(root, folder, ext):
    path = root / "linux/appearance" / folder
    require(path.is_dir() and not path.is_symlink() and not path.parent.is_symlink(), "Invalid appearance catalog")
    return {identifier(p.stem): regular(root, p.relative_to(root)) for p in sorted(path.glob("*" + ext))}


@lru_cache(maxsize=12)
def decode_image(data):
    require(len(data) <= 20 * 1024 * 1024 and data[:4] == b"RIFF" and data[8:12] == b"WEBP",
            "Invalid or oversized WebP wallpaper")
    magick = shutil.which("magick")
    require(magick, "ImageMagick (magick) required for wallpaper validation")
    subprocess.run([magick, "-regard-warnings", "-limit", "memory", "128MiB", "-limit", "map", "256MiB",
                    "-limit", "disk", "512MiB", "webp:-", "-resize", "1x1!", "null:"],
                   input=data, capture_output=True, check=True, timeout=20)


def wallpapers(root):
    result = {}
    for name, path in catalog(root, "wallpapers", ".webp").items():
        require(path.stat().st_size <= 20 * 1024 * 1024, "Oversized wallpaper")
        data = path.read_bytes()
        decode_image(data)
        result[name] = data
    return result


def wallpaper_colors(data, base):
    magick = shutil.which("magick")
    if not magick:
        raise ValueError("Wallpaper palette generation requires ImageMagick (magick)")
    result = subprocess.run(
        [magick, "webp:-", "-thumbnail", "64x64!", "-alpha", "off",
         "-colorspace", "sRGB", "-colors", "12", "-depth", "8",
         "-format", "%c", "histogram:info:-"],
        input=data, capture_output=True, check=True, timeout=20,
    )
    samples = [(int(n), color.lower()) for n, color in
               re.findall(r"^\s*(\d+):.*?\s(#[0-9a-fA-F]{6})(?=\s)", result.stdout.decode(), re.M)]
    if not samples:
        raise ValueError("No colours extracted from wallpaper")
    # Prefer visible saturated colours; weight against rare individual pixels.
    def score(sample):
        count, color = sample
        _, saturation, value = colorsys.rgb_to_hsv(*(c/255 for c in rgb(color)))
        return (count**.45) * (.2 + saturation) * (.25 + value)
    dominant = max(samples, key=lambda sample: sample[0])[1]
    accent = max(samples, key=score)[1]
    background = mix("#101014", dominant, .12)
    surface = mix(background, dominant, .16)
    surface_hover = mix(surface, "#ffffff", .08)
    accent = readable(accent, surface_hover)
    accent_text = max(("#101014", "#ffffff"), key=lambda c: contrast(c, accent))
    return {**base, "background": background, "surface": surface,
            "surfaceHover": surface_hover, "border": mix(surface, "#ffffff", .20),
            "text": readable("#e6e6e6", surface_hover), "textMuted": readable("#a0a0a0", surface_hover),
            "accent": accent, "accentHover": mix(accent, "#ffffff", .15),
            "accentText": accent_text}


def validate_components(components):
    require(isinstance(components, dict) and set(components) <= COMPONENTS, "Unknown appearance component")
    for name, profile in components.items():
        require(isinstance(profile, dict) and set(profile) <= {"variant", "style", "colors"}, "Invalid component profile")
        variant = identifier(profile.get("variant", "default"))
        require(name not in {"hyprland", "foot", "yazi", "zed", "starship"} or variant == "default",
                f"Unsupported adapter variant: {name}")
        validate_style(profile.get("style", {}), partial=True)
        validate_colors(profile.get("colors", {}), partial=True)
    return components


def merge_components(base, overrides):
    result = {}
    for name in base.keys() | overrides.keys():
        a, b = base.get(name, {}), overrides.get(name, {})
        result[name] = {
            "variant": b.get("variant", a.get("variant", "default")),
            "style": {**a.get("style", {}), **b.get("style", {})},
            "colors": {**a.get("colors", {}), **b.get("colors", {})},
        }
    return result


PANEL_RANGES = {"height": (18, 64), "sideMargin": (0, 24), "spacing": (0, 24),
              "islandWidth": (120, 600), "notchRadius": (0, 20),
              "clockFontPixels": (8, 32), "dateFontPixels": (8, 32),
              "workspaceDot": (2, 12), "sideTopInset": (0, 12),
              "workspaceActiveWidth": (6, 48), "workspaceSpacing": (0, 24),
              "workspacePadding": (0, 40), "trayPadding": (0, 16)}

def validate_panel(panel):
    require(isinstance(panel, dict) and set(panel) == set(PANEL_RANGES) | {"opacity", "clockFormat", "dateFormat", "workspaceAppearance"},
            "Invalid panel profile keys")
    for key, (low, high) in PANEL_RANGES.items():
        require(type(panel[key]) is int and low <= panel[key] <= high, f"Invalid panel {key}")
    require(panel["sideTopInset"] < panel["height"], "Invalid panel side height")
    require(panel["workspaceActiveWidth"] >= panel["workspaceDot"], "Invalid workspace active width")
    require(type(panel["opacity"]) in (int, float) and 0 < panel["opacity"] <= 1, "Invalid panel opacity")
    require(panel["workspaceAppearance"] in ("dots", "numbers", "labels"), "Invalid workspace indicator style")
    for key in ("clockFormat", "dateFormat"):
        require(isinstance(panel[key], str) and 0 < len(panel[key]) <= 32 and
                all(32 <= ord(c) < 127 for c in panel[key]), f"Invalid panel {key}")
    return panel


def panel_overrides(value):
    require(isinstance(value, dict), "Invalid panel overrides")
    return value


def resolve_preset(root, preset_id, overrides=None):
    identifier(preset_id)
    presets = catalog(root, "presets", ".json")
    require(preset_id in presets, f"Unknown preset: {preset_id}")
    preset = (overrides or {}).get(preset_id)
    if preset is None:
        preset = read_json(root, presets[preset_id].relative_to(root))
    require(isinstance(preset, dict) and set(preset) <= {"name", "style", "components", "colors", "wallpaper", "panel"},
            "Invalid preset profile")
    require(isinstance(preset.get("name"), str) and 0 < len(preset["name"]) <= 128
            and all(ord(c) >= 32 for c in preset["name"]), "Invalid preset name")
    return (validate_style(preset.get("style", {}), partial=True),
            validate_components(preset.get("components", {})), preset)


def inherited_wallpaper(theme, preset, assets):
    """Keep the matching wallpaper where available, otherwise use the baseline."""
    return preset.get("wallpaper", theme if theme in assets else "f40")


def resolve_appearance(root, theme="f40", mode="fixed", wallpaper=None, assets=None, *, theme_override=None, preset_overrides=None):
    identifier(theme)
    require(mode in MODES, "Unknown palette mode")
    themes = catalog(root, "themes", ".json")
    require(theme in themes, f"Unknown theme: {theme}")
    palette = read_json(root, themes[theme].relative_to(root)) if theme_override is None else theme_override
    require(isinstance(palette, dict) and {"name"} <= set(palette)
            and set(palette) <= {"name","colors","style","wallpaper","components","preset","panel"}, "Invalid theme profile")
    require(isinstance(palette["name"], str) and 0 < len(palette["name"]) <= 128
            and all(ord(c) >= 32 for c in palette["name"]), "Invalid theme name")
    style = validate_style(read_json(root, "linux/appearance/style.json"))
    preset_style, preset_components, preset = resolve_preset(root, palette.get("preset", "minimal"), preset_overrides)
    theme_style = validate_style(palette.get("style", {}), partial=True)
    style = {**style, **preset_style, **theme_style}
    colors = validate_colors({**DEFAULT_COLORS, **validate_colors(preset.get("colors", {}), partial=True),
                              **validate_colors(palette.get("colors", {}), partial=True)})
    # Preserve old user-selected shared defaults; new edits belong to the theme.
    base_panel = read_json(root, "linux/quickshell/panel.json")
    legacy = read_json(root, "linux/desktop.json").get("workspaceAppearance")
    if legacy is not None:
        base_panel["workspaceAppearance"] = legacy
    preset_panel = validate_panel({**base_panel, **panel_overrides(preset.get("panel", {}))})
    panel = validate_panel({**preset_panel,
                            **panel_overrides(palette.get("panel", {}))})
    assets = wallpapers(root) if assets is None else assets
    wallpaper_id = identifier(wallpaper if wallpaper is not None else palette.get("wallpaper", inherited_wallpaper(theme, preset, assets)))
    require(wallpaper_id in assets, f"Unknown wallpaper: {wallpaper_id}")
    if mode == "wallpaper":
        colors = wallpaper_colors(assets[wallpaper_id], colors)
    components = merge_components(preset_components, validate_components(palette.get("components", {})))
    require(isinstance(components, dict) and set(components) <= COMPONENTS, "Unknown appearance component")
    resolved = {}
    for name, profile in components.items():
        require(isinstance(profile, dict) and set(profile) <= {"variant","style","colors"}, "Invalid component profile")
        variant = identifier(profile.get("variant", "default"))
        require(name not in {"hyprland", "foot", "yazi", "zed", "starship"} or variant == "default",
                f"Unsupported adapter variant: {name}")
        component_style = {**style, **validate_style(profile.get("style", {}), partial=True)}
        component_colors = {**colors, **validate_colors(profile.get("colors", {}), partial=True)}
        resolved[name] = {"variant": variant, "style": component_style, "colors": component_colors}
    return {"version": 1, "theme": theme, "name": palette["name"], "paletteMode": mode,
            "wallpaper": f".local/share/wallpapers/{wallpaper_id}.webp",
            "wallpaperId": wallpaper_id, "style": style, "colors": colors, "components": resolved, "panel": panel,
            "overrides": {"style": sorted(set(preset_style) | set(theme_style)),
                          "panel": sorted(set(preset.get("panel", {})) | set(palette.get("panel", {}))),
                          "components": {name: {"style":sorted(profile.get("style", {})), "colors":sorted(profile.get("colors", {}))}
                                         for name,profile in components.items()}}}


def component(appearance, owner):
    return appearance["components"].get(owner, {"variant": "default", "style": appearance["style"],
                                                "colors": appearance["colors"]})


# Foot's extended ANSI slots preserve indexed prompt cells during live palette
# changes. Keep 0–15 untouched for existing terminal application semantics.
PROMPT_SLOT = 240

def prompt_palette(appearance):
    selected = component(appearance, "starship")
    colors, style = selected["colors"], selected["style"]
    endpoint = {"foreground": colors["text"], "background": colors["background"],
                "light": "#ffffff", "dark": "#000000"}[style["promptGradient"]]
    result = []
    for index in range(4):
        bg = mix(colors["accent"], endpoint, index * style["promptGradientStep"] / 100)
        fg = max(("#000000", "#ffffff"), key=lambda c: contrast(c, bg))
        result.extend((bg, fg))
    return result


def prompt_slots(appearance):
    """Eight segment background/text slots plus error character colour."""
    return dict(enumerate([*prompt_palette(appearance),
                           component(appearance, "starship")["colors"]["red"]], PROMPT_SLOT))


def foot_palette_payload(appearance):
    colors = component(appearance, "foot")["colors"]
    palette = values(appearance, "foot")
    slots = prompt_slots(appearance)
    if not all(re.fullmatch(r"#[0-9a-fA-F]{6}", c) for c in [*colors.values(), *slots.values()]):
        raise ValueError("Invalid palette")
    commands = [(10, colors["text"]), (11, colors["background"]),
                (12, colors["accent"]), (17, colors["accent"]), (19, colors["accentText"])]
    payload = "".join(f"\x1b]{n};{c}\x1b\\" for n, c in commands)
    for i in range(16):
        key = f"regular{i}" if i < 8 else f"bright{i-8}"
        payload += f"\x1b]4;{i};#{palette[key]}\x1b\\"
    for i, color in slots.items():
        payload += f"\x1b]4;{i};{color}\x1b\\"
    return payload



def values(appearance, owner):
    selected = component(appearance, owner)
    style, colors = selected["style"], selected["colors"]
    values = {**style, **colors}
    values.update({f"{k}Hex": v[1:] for k, v in colors.items()})
    ansi = [colors["background"], colors["red"], colors["green"], colors["yellow"],
            colors["blue"], mix(colors["red"], colors["blue"], .5),
            colors["accent"], colors["text"]]
    bright = [colors["textMuted"]] + [mix(c, "#ffffff", .20) for c in ansi[1:7]] + ["#ffffff"]
    for i, (regular, intense) in enumerate(zip(ansi, bright)):
        values[f"regular{i}"] = regular[1:]
        values[f"bright{i}"] = intense[1:]
    return values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--theme", default="f40")
    parser.add_argument("--palette", choices=MODES, default="fixed")
    parser.add_argument("--wallpaper")
    args = parser.parse_args()
    try:
        print(json.dumps(resolve_appearance(ROOT, args.theme, args.palette, args.wallpaper), indent=2))
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"Appearance error: {exc}\n")


if __name__ == "__main__":
    main()
