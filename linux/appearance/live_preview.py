"""Apply only reversible live appearance values; source files remain untouched."""
import json
import shutil
import subprocess
import sys
from appearance.generate import component, prompt_slots


def render_apps(root, home, appearance):
    """Reuse the normal selected-module renderer; never touch inactive or unmanaged files."""
    import deploy
    from resolve import resolve, read
    from targets import regular_source
    from render import render
    state = deploy.read_json(deploy.state_path(home) / "state.json") or {}
    plan = {**resolve(root, state["profile"]), "appearance": appearance}
    result = {}
    for owner in ("foot", "yazi", "zed", "starship"):
        if owner not in plan["selected"]:
            continue
        folder = root / "apps" / owner
        manifest = read(regular_source(folder, "deploy.toml"))
        for source, target in manifest["files"].items():
            if target in deploy.PREVIEW_TARGETS and source in manifest.get("render", {}):
                result[target] = render(root, owner, source, target, manifest["render"][source], regular_source(folder, source).read_bytes(), plan)
    return result


def lua_config(appearance, previous=None):
    """Generate only changed native values; no compositor reload for a theme."""
    def properties(a):
        style=component(a,"hyprland")["style"]
        colors=component(a,"hyprland")["colors"]
        rgba=lambda c: "rgba("+c[1:]+"ff)"
        return {
            "general":{"gaps_in":style["gapInner"],"gaps_out":style["gapOuter"],
                       "border_size":style["borderWidth"],"col":{"active_border":rgba(colors["accent"]),"inactive_border":rgba(colors["border"])}},
            "misc":{"background_color":rgba(colors["background"])},
            "decoration":{"rounding":style["windowRadius"],"active_opacity":style["windowOpacity"],
                          "inactive_opacity":style["inactiveWindowOpacity"],
                          "shadow":{"enabled":style["shadowEnabled"]},
                          "blur":{"enabled":style["blurEnabled"],"size":style["blurSize"],"passes":style["blurPasses"]}}}
    def diff(new, old):
        output={}
        for key,value in new.items():
            if isinstance(value,dict):
                sub=diff(value,old.get(key,{}))
                if sub: output[key]=sub
            elif key not in old or old[key]!=value:
                output[key]=value
        return output
    def lua(v):
        if isinstance(v,bool): return str(v).lower()
        if isinstance(v,(int,float)): return str(v)
        if isinstance(v,dict): return "{"+",".join(k+"="+lua(value) for k,value in v.items())+"}"
        return json.dumps(v)
    commands=[]
    changed=diff(properties(appearance),properties(previous) if previous else {})
    if changed: commands.append("hl.config("+lua(changed)+")")
    def flags(a):
        style=component(a,"hyprland")["style"]
        return {"configsSurfaceBlur":style["blurEnabled"],
                "configsPanelBlur":all(component(a,name)["style"]["blurEnabled"] for name in ("hyprland","panel","island")),
                "configsSetRefraction":style["blurEnabled"] and style["refractionEnabled"]}
    old_flags=flags(previous) if previous else {}
    for key,value in flags(appearance).items():
        if old_flags.get(key)!=value:
            call=key+"("+lua(value)+")" if key=="configsSetRefraction" else key+":set_enabled("+lua(value)+")"
            commands.append("if "+key+" then "+call+" end")
    style=component(appearance,"hyprland")["style"]
    prior=component(previous,"hyprland")["style"] if previous else {}
    for key,env in (("cursorTheme","XCURSOR_THEME"),("cursorTheme","HYPRCURSOR_THEME"),("cursorSize","XCURSOR_SIZE"),("cursorSize","HYPRCURSOR_SIZE")):
        if prior.get(key)!=style[key]:
            commands.append("hl.env("+lua(env)+","+lua(str(style[key]))+")")
    return "; ".join(commands)


def cursor_commands(home, appearance, previous=None, *, overlay=False):
    """Hyprland 0.56+ reloads XCursor on setcursor fallback as well as Hyprcursor.
    Only preview installed, reversible endpoints. GTK reads its own GSettings.
    """
    from settings.catalog import is_hyprcursor, is_xcursor
    style=component(appearance,"hyprland")["style"]
    prior=component(previous,"hyprland")["style"] if previous else {}
    theme,size=style["cursorTheme"],style["cursorSize"]
    theme_changed=theme!=prior.get("cursorTheme")
    size_changed=size!=prior.get("cursorSize")
    if not (theme_changed or size_changed):
        return []
    installed=lambda name: is_hyprcursor(home,name) or is_xcursor(home,name)
    commands=[]
    if installed(theme) and (not overlay or (prior and installed(prior["cursorTheme"]))):
        commands.append(["hyprctl","setcursor",theme,str(size)])
    if shutil.which("gsettings"):
        if theme_changed and is_xcursor(home,theme) and (not overlay or (prior and is_xcursor(home,prior["cursorTheme"]))):
            commands.append(["gsettings","set","org.gnome.desktop.interface","cursor-theme",theme])
        if size_changed:
            commands.append(["gsettings","set","org.gnome.desktop.interface","cursor-size",str(size)])
    return commands


def foot_command(root, appearance):
    return [sys.executable, str(root / "linux/appearance/foot-live.py"), json.dumps(appearance)]


def apply(root, home, appearance, previous=None, runner=subprocess.run, *, overlay=False, restore=False, force_foot=False):
    """Use resolved, validated profiles only; skip unchanged adapters."""
    failures = []
    if overlay or restore:
        import deploy
        try:
            if restore:
                with deploy.lock(deploy.state_path(home)):
                    deploy.restore_preview_files(home)
            else:
                failures.extend(deploy.overlay_preview_files(home, render_apps(root, home, appearance)))
        except (OSError, ValueError, KeyError) as exc:
            failures.append(str(exc))
    commands = []
    config=lua_config(appearance,previous)
    if config:
        commands.append(["hyprctl", "eval", config])
    commands.extend(cursor_commands(home,appearance,previous,overlay=overlay))
    colors = component(appearance, "foot")["colors"]
    if (force_foot or restore or previous is None or component(previous, "foot")["colors"] != colors
            or prompt_slots(previous) != prompt_slots(appearance)):
        commands.append(foot_command(root, appearance))
    if previous is None or previous["wallpaper"] != appearance["wallpaper"]:
        commands.append(["awww", "img", "--transition-type", "none", str(home / appearance["wallpaper"])])
    for command in commands:
        try:
            result = runner(command, capture_output=True, text=True, check=True, timeout=10)
            if command[0] == "hyprctl" and result.stdout.strip().lower() not in ("", "ok"):
                failures.append(result.stdout.strip())
            if command[0] == sys.executable and getattr(result, "stderr", "").strip():
                failures.append(result.stderr.strip())
        except (OSError, subprocess.SubprocessError) as exc:
            failures.append(str(exc))
    return "; ".join(failures)
