"""Resolve a palette and shared style, without writing to the user's home."""
import argparse
import colorsys
import json
import math
from pathlib import Path
import re
import shutil
from string import Template
import subprocess

ROOT = Path(__file__).resolve().parents[2]
THEMES = ("f40", "iss", "pantheon")
MODES = ("fixed", "wallpaper")
COLORS = set("background surface surfaceHover border text textMuted accent accentHover accentText red green yellow blue".split())
HEX = re.compile(r"#[0-9a-fA-F]{6}")
STYLE = {
    "fontFamily": str, "fontMono": str, "terminalFontSize": int, "padding": int,
    "radius": int, "borderWidth": int, "gapInner": int, "gapOuter": int,
    "backgroundOpacity": float, "windowOpacity": float, "inactiveWindowOpacity": float,
    "blurEnabled": bool, "blurSize": int, "blurPasses": int, "shadowEnabled": bool,
    "animationMs": int, "cursorSize": int, "cursorTheme": str, "iconTheme": str,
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


def read_style(folder):
    style = json.loads((folder / "style.json").read_text())
    if set(style) != set(STYLE):
        raise ValueError("Invalid shared style keys")
    for key, kind in STYLE.items():
        value = style[key]
        if kind is float:
            valid = type(value) in (float, int) and math.isfinite(value) and 0 < value <= 1
        elif kind is int:
            valid = type(value) is int and 0 <= value <= 1000
        elif kind is str:
            valid = type(value) is str and bool(re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9 ._-]*", value))
        else:
            valid = type(value) is bool
        if not valid:
            raise ValueError(f"Invalid style token: {key}")
    for key in ("terminalFontSize", "blurSize", "blurPasses", "cursorSize"):
        if not style[key]:
            raise ValueError(f"{key} must be positive")
    return style


def wallpaper_colors(path, base):
    magick = shutil.which("magick")
    if not magick:
        raise ValueError("Wallpaper palette generation requires ImageMagick (magick)")
    result = subprocess.run(
        [magick, str(path), "-thumbnail", "64x64!", "-alpha", "off",
         "-colorspace", "sRGB", "-colors", "12", "-depth", "8",
         "-format", "%c", "histogram:info:-"],
        capture_output=True, text=True, check=True, timeout=20,
    )
    samples = [(int(n), color.lower()) for n, color in
               re.findall(r"^\s*(\d+):.*?\s(#[0-9a-fA-F]{6})(?=\s)", result.stdout, re.M)]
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
    accent = readable(accent, surface)
    accent_text = max(("#101014", "#ffffff"), key=lambda c: contrast(c, accent))
    return {**base, "background": background, "surface": surface,
            "surfaceHover": surface_hover, "border": mix(surface, "#ffffff", .20),
            "text": readable("#e6e6e6", surface), "textMuted": readable("#a0a0a0", surface),
            "accent": accent, "accentHover": mix(accent, "#ffffff", .15),
            "accentText": accent_text}


def resolve_appearance(root, theme="f40", mode="fixed"):
    if theme not in THEMES or mode not in MODES:
        raise ValueError("Unknown theme or palette mode")
    folder = root / "linux/appearance"
    style = read_style(folder)
    palette = json.loads((folder / "themes" / (theme + ".json")).read_text())
    colors = palette["colors"]
    if set(colors) != COLORS or any(not isinstance(c, str) or not HEX.fullmatch(c) for c in colors.values()):
        raise ValueError(f"Invalid palette: {theme}")
    colors = {key: value.lower() for key, value in colors.items()}
    wallpaper = folder / "wallpapers" / (theme + ".webp")
    with wallpaper.open("rb") as stream:
        header = stream.read(12)
    if header[:4] != b"RIFF" or header[8:] != b"WEBP":
        raise ValueError(f"Invalid wallpaper: {wallpaper}")
    if mode == "wallpaper":
        colors = wallpaper_colors(wallpaper, colors)
    return {"version": 1, "theme": theme, "name": palette["name"], "paletteMode": mode,
            "wallpaper": f".local/share/wallpapers/{theme}.webp",
            "style": style, "colors": colors}


def adapters(root, appearance, selected):
    """Render only selected apps' templates from semantic colour/style tokens."""
    style, colors = (appearance[k] for k in ("style", "colors"))
    values = {**style, **colors}
    values.update({f"{k}Hex": v[1:] for k, v in colors.items()})
    ansi = [colors["background"], colors["red"], colors["green"], colors["yellow"],
            colors["blue"], mix(colors["red"], colors["blue"], .5),
            colors["accent"], colors["text"]]
    bright = [colors["textMuted"]] + [mix(c, "#ffffff", .20) for c in ansi[1:7]] + ["#ffffff"]
    for i, (regular, intense) in enumerate(zip(ansi, bright)):
        values[f"regular{i}"] = regular[1:]
        values[f"bright{i}"] = intense[1:]
    result = {}
    def render(path):
        return Template((root / path).read_text()).substitute(values)
    if "foot" in selected and (root / "apps/foot/foot.ini").read_text().strip():
        result["foot"] = render("apps/foot/foot.ini") + "\n" + render("apps/foot/theme.ini.template")
    if "yazi" in selected:
        result["yazi"] = render("apps/yazi/theme.toml.template")
    if "zed" in selected:
        result["zed"] = render("apps/zed/theme.json.template")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--theme", choices=THEMES, default="f40")
    parser.add_argument("--palette", choices=MODES, default="fixed")
    args = parser.parse_args()
    try:
        print(json.dumps(resolve_appearance(ROOT, args.theme, args.palette), indent=2))
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"Appearance error: {exc}\n")


if __name__ == "__main__":
    main()
