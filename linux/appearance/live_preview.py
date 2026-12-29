"""Apply only reversible live appearance values; source files remain untouched."""
import json
import subprocess
import sys
from appearance.generate import component


def lua_config(appearance):
    style = component(appearance, "hyprland")["style"]
    colors = component(appearance, "hyprland")["colors"]
    def lua(v):
        if isinstance(v, bool):
            return str(v).lower()
        if isinstance(v, (int, float)):
            return str(v)
        return json.dumps(v)
    def table(d):
        return "{" + ",".join(k+"="+(table(v) if isinstance(v, dict) else lua(v)) for k,v in d.items()) + "}"
    def rgba(c):
        return "rgba(" + c[1:] + "ff)"
    return "hl.config(" + table({
        "general": {"gaps_in":style["gapInner"], "gaps_out":style["gapOuter"],
                    "border_size":style["borderWidth"],
                    "col":{"active_border":rgba(colors["accent"]),"inactive_border":rgba(colors["border"])}},
        "decoration":{"rounding":style["windowRadius"],"active_opacity":style["windowOpacity"],
                      "inactive_opacity":style["inactiveWindowOpacity"],
                      "shadow":{"enabled":style["shadowEnabled"]},
                      "blur":{"enabled":style["blurEnabled"],"size":style["blurSize"],"passes":style["blurPasses"]}}
    }) + ")"


def apply(root, home, appearance, previous=None, runner=subprocess.run):
    """Use resolved, validated profiles only; skip unchanged adapters."""
    commands = []
    if previous is None or lua_config(previous) != lua_config(appearance):
        commands.append(["hyprctl", "eval", lua_config(appearance)])
    colors = component(appearance, "foot")["colors"]
    if previous is None or component(previous, "foot")["colors"] != colors:
        commands.append([sys.executable, str(root / "linux/appearance/foot-live.py"), json.dumps(colors)])
    if previous is None or previous["wallpaper"] != appearance["wallpaper"]:
        commands.append(["awww", "img", "--transition-type", "none", str(home / appearance["wallpaper"])])
    failures = []
    for command in commands:
        try:
            result = runner(command, capture_output=True, text=True, check=True, timeout=10)
            if command[0] == "hyprctl" and "error" in result.stdout.lower():
                failures.append(result.stdout.strip())
        except (OSError, subprocess.SubprocessError) as exc:
            failures.append(str(exc))
    return "; ".join(failures)
