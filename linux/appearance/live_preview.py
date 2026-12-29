"""Apply only reversible live appearance values; source files remain untouched."""
import json
import subprocess
import sys
from appearance.generate import component


def render_apps(root, home, appearance):
    """Reuse the normal selected-module renderer; never touch inactive or unmanaged files."""
    import deploy
    from resolve import resolve, read
    from targets import regular_source
    from render import render
    state = deploy.read_json(deploy.state_path(home) / "state.json") or {}
    plan = {**resolve(root, state["profile"]), "appearance": appearance}
    result = {}
    for owner in ("foot", "yazi", "zed"):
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
    for key,env in (("cursorTheme","XCURSOR_THEME"),("cursorSize","XCURSOR_SIZE"),("cursorSize","HYPRCURSOR_SIZE")):
        if prior.get(key)!=style[key]:
            commands.append("hl.env("+lua(env)+","+lua(str(style[key]))+")")
    return "; ".join(commands)


def apply(root, home, appearance, previous=None, runner=subprocess.run, *, overlay=False, restore=False):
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
    # setcursor is compatible with installed Hyprcursor themes only. During
    # preview both endpoints must support it so Cancel can restore the cursor.
    from settings.catalog import is_hyprcursor
    style=component(appearance,"hyprland")["style"]
    prior=component(previous,"hyprland")["style"] if previous else {}
    if any(style[k]!=prior.get(k) for k in ("cursorTheme","cursorSize")):
        compatible=is_hyprcursor(home,style["cursorTheme"])
        reversible=bool(prior) and is_hyprcursor(home,prior["cursorTheme"])
        if compatible and (not overlay or reversible):
            commands.append(["hyprctl","setcursor",style["cursorTheme"],str(style["cursorSize"])])
    colors = component(appearance, "foot")["colors"]
    if previous is None or component(previous, "foot")["colors"] != colors:
        commands.append([sys.executable, str(root / "linux/appearance/foot-live.py"), json.dumps(colors)])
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
