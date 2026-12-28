"""Render the trial greeter from the existing theme profile, not Noctalia's mutable state."""
import argparse
import json
from pathlib import Path
import re
import shutil
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/appearance"))
from generate import component, contrast, resolve_appearance

SESSION = "Personal Noctalia (Umbriel)"
MARKER = "# Managed by configs experimental/noctalia VM trial"
WRAPPER = "/usr/local/bin/configs-noctalia-session"
WALLPAPER = "/var/lib/noctalia-greeter/personal-wallpaper.webp"


def render(profile):
    login = component(profile, "login")
    s, c = login["style"], login["colors"]
    q = json.dumps

    def fg(bg):
        return max((c["text"], c["background"]), key=lambda x: contrast(x, bg))

    palette = {
        "primary": c["accent"], "on_primary": c["accentText"],
        "secondary": c["blue"], "on_secondary": fg(c["blue"]),
        "tertiary": c["yellow"], "on_tertiary": fg(c["yellow"]),
        "error": c["red"], "on_error": fg(c["red"]),
        "surface": c["background"], "on_surface": c["text"],
        "surface_variant": c["surface"], "on_surface_variant": c["textMuted"],
        "outline": c["border"], "shadow": c["background"],
        "hover": c["surfaceHover"], "on_hover": c["text"],
    }
    cfg = f'''{MARKER}
[session]
default = {q(SESSION)}

[appearance]
scheme = "Synced"
theme_mode = "dark"
font_family = {q(s["fontFamily"])}
hide_logo = true

[appearance.palette]
'''
    cfg += "".join(f"{k} = {q(v)}\n" for k, v in palette.items())
    cfg += f'''
[appearance.wallpaper]
path = {q(WALLPAPER)}
fill_mode = "crop"

[clock]
enabled = true
position = "above-panel"

[keyboard]
layout = "gb"
'''
    tomllib.loads(cfg)
    return cfg


def merge_greetd(original):
    """Preserve all unrelated config text; refuse nonfresh or unfamiliar auth setups."""
    data = tomllib.loads(original)
    if "initial_session" in data:
        raise ValueError("Refusing to replace an existing automatic login")
    session = data.get("default_session", {})
    if session.get("user") != "greeter":
        raise ValueError("Expected the fresh Arch greeter user")
    command = session.get("command", "")
    new = "/usr/bin/noctalia-greeter-session"
    if command == new:
        return original
    if command.split()[:1] not in (["agreety"], ["/usr/bin/agreety"]):
        raise ValueError("Existing custom greetd command; refusing to replace it")
    # Replace only a single-line command inside default_session. Verify the
    # semantic diff as well, rather than silently discarding unknown settings.
    start = re.search(r"(?m)^\s*\[default_session\]\s*(?:#.*)?$", original)
    if not start:
        raise ValueError("Expected a regular [default_session] table")
    rest = original[start.end():]
    end = re.search(r"(?m)^\s*\[", rest)
    stop = end.start() if end else len(rest)
    section, count = re.subn(r"(?m)^([ \t]*command\s*=).*?$",
                             lambda m: m[1] + ' "' + new + '"', rest[:stop])
    if count != 1:
        raise ValueError("Expected exactly one greetd command")
    result = original[:start.end()] + section + rest[stop:]
    data["default_session"]["command"] = new
    if tomllib.loads(result) != data:
        raise ValueError("Unexpected greetd configuration change")
    return result


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--theme", default="f40")
    p.add_argument("--greetd", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    args = p.parse_args()
    profile = resolve_appearance(ROOT, args.theme)
    # The resolver validates theme IDs; additionally restrict desktop Exec arguments.
    if not re.fullmatch(r"[a-z][a-z0-9-]{0,63}", args.theme):
        p.error("Invalid theme ID")
    args.output.mkdir(mode=0o700, exist_ok=False)
    (args.output / "greeter.toml").write_text(render(profile))
    (args.output / "greetd.toml").write_text(merge_greetd(args.greetd.read_text()))
    (args.output / "session.desktop").write_text(
        f"[Desktop Entry]\nName={SESSION}\nComment=Personal Noctalia trial\n"
        f"Exec={WRAPPER} {args.theme}\nType=Application\nDesktopNames=Umbriel\n")
    shutil.copyfile(ROOT / "linux/appearance/wallpapers" / (profile["wallpaperId"] + ".webp"),
                    args.output / "wallpaper.webp")


if __name__ == "__main__":
    main()
