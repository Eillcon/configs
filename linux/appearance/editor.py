"""Validate, preview and save edits to the active source theme via Chezmoi."""
import argparse
from contextlib import contextmanager
import copy
import json
from pathlib import Path
import stat
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
sys.path.insert(0, str(ROOT / "linux"))
from appearance.generate import (COLORS, COMPONENTS, STYLE, catalog, identifier,
                                 read_json, resolve_appearance, unique_pairs)
import deploy
from settings.catalog import installed_options
from appearance.manager import inventory, manage


def session(root, home):
    state = deploy.read_json(deploy.state_path(home) / "state.json")
    deploy.require(state and state.get("profile"), "Apply the desktop configuration first")
    theme = identifier(state["theme"])
    path = catalog(root, "themes", ".json")[theme]
    raw = path.read_bytes()
    return state, path, json.loads(raw, object_pairs_hook=unique_pairs), deploy.digest(raw)


def candidate(source, changes):
    deploy.require(isinstance(changes, list) and len(changes) <= 1024, "Invalid edit list")
    result = copy.deepcopy(source)
    for edit in changes:
        deploy.require(isinstance(edit, dict) and set(edit) == {"group", "key", "component", "value"},
                       "Invalid edit")
        group, key, component, value = (edit[k] for k in ("group", "key", "component", "value"))
        deploy.require(isinstance(group, str) and isinstance(key, str) and isinstance(component, str), "Invalid edit key")
        if group in ("preset", "wallpaper"):
            deploy.require(key == group and not component, "Invalid profile selection")
            if value is None:
                result.pop(group, None)
            else:
                result[group] = identifier(value)
            continue
        if group == "variant":
            deploy.require(key == "variant" and component in COMPONENTS and value is None,
                           "Invalid component variant reset")
            components = result.get("components", {})
            parent = components.get(component, {})
            parent.pop("variant", None)
            if not parent:
                components.pop(component, None)
            if not components:
                result.pop("components", None)
            continue
        deploy.require(group in ("style", "colors", "panel"), "Invalid setting group")
        if group == "style":
            deploy.require(key in STYLE, "Unknown style token")
        if group == "colors":
            deploy.require(key in COLORS, "Unknown colour token")
        if component:
            deploy.require(component in COMPONENTS and group != "panel", "Invalid component edit")
            parent = result.setdefault("components", {}).setdefault(component, {})
        else:
            parent = result
        section = parent.setdefault(group, {})
        if value is None:
            section.pop(key, None)
        else:
            section[key] = value
        if not section:
            parent.pop(group, None)
        if component and not parent:
            result["components"].pop(component, None)
            if not result["components"]:
                result.pop("components")
    return result


def preset_session(root, source, selected=None):
    preset_id = identifier(selected if selected is not None else source.get("preset", "minimal"))
    presets=catalog(root,"presets",".json")
    deploy.require(preset_id in presets,"Selected preset no longer exists")
    path=presets[preset_id]
    raw = path.read_bytes()
    return preset_id, path, json.loads(raw, object_pairs_hook=unique_pairs), deploy.digest(raw)


def prepare_profiles(root, home, request=None):
    state, path, source, sha = session(root, home)
    if isinstance(request, dict) and "activeTheme" in request:
        deploy.require(request["activeTheme"]==state["theme"],"Active theme changed; reopen settings")
        selected_theme=identifier(request.get("theme"))
        theme_paths=catalog(root,"themes",".json")
        deploy.require(selected_theme in theme_paths,"Selected theme no longer exists")
        path=theme_paths[selected_theme]
        raw=path.read_bytes()
        source=json.loads(raw,object_pairs_hook=unique_pairs)
        sha=deploy.digest(raw)
    selected = request.get("preset", {}).get("id") if isinstance(request, dict) and isinstance(request.get("preset"), dict) else None
    preset_id, preset_path, preset_source, preset_sha = preset_session(root, source, selected)
    preset_edited = preset_source
    changes = []
    if request is not None:
        deploy.require(isinstance(request, dict) and {"theme","sha","changes"}<=set(request)<={"theme","sha","changes","preset","activeTheme"},
                       "Invalid editor request")
        deploy.require(request["theme"] == path.stem and request["sha"] == sha,
                       "Active theme or source changed; reopen settings")
        changes = request["changes"]
        if "preset" in request:
            req = request["preset"]
            deploy.require(isinstance(req, dict) and set(req) == {"id", "sha", "changes"} and
                           req["id"] == preset_id and req["sha"] == preset_sha,
                           "Selected preset or source changed; reopen settings")
            deploy.require(isinstance(req["changes"], list) and all(isinstance(e, dict) and e.get("group") != "preset" for e in req["changes"]),
                           "A preset cannot inherit another preset")
            preset_edited = candidate(preset_source, req["changes"])
    edited = candidate(source, changes)
    overrides = {preset_id: preset_edited}
    # Validate the edited preset even when the theme simultaneously changes its inheritance.
    if preset_edited != preset_source:
        preset_profile(root, preset_id, preset_edited, overrides)
    # All themes sharing the preset must still resolve, not just the current theme.
    for theme in catalog(root, "themes", ".json"):
        if theme == path.stem or preset_edited != preset_source:
            resolve_appearance(root, theme, theme_override=edited if theme == path.stem else None,
                               preset_overrides=overrides)
    resolved = resolve_appearance(root, state["theme"], state.get("palette", "fixed"), state.get("wallpaper"),
                                  theme_override=edited if path.stem==state["theme"] else None, preset_overrides=overrides)
    return (state, path, source, sha, edited, resolved), (preset_path, preset_source, preset_sha, preset_edited)


def prepare(root, home, request=None):
    return prepare_profiles(root, home, request)[0]


def preset_profile(root, preset_id, source, overrides=None, assets=None):
    # Resolve the preset without any theme-specific overrides. A preset need not
    # be referenced by a theme; f40 is only the fallback wallpaper, not its palette.
    stub={"name":source["name"],"preset":preset_id}
    if "wallpaper" not in source:
        stub["wallpaper"]="f40"
    return resolve_appearance(root,"f40",assets=assets,theme_override=stub,preset_overrides=overrides)


def response(root, state, source, sha, appearance, preset_overrides=None, theme_overrides=None, assets=None):
    preset_id, _, preset_source, preset_sha = preset_session(root, source)
    profiles={}
    for key in catalog(root,"presets",".json"):
        _, _, stored, digest=preset_session(root,source,key)
        candidate_source=(preset_overrides or {}).get(key,stored)
        profiles[key]={"id":key,"source":candidate_source,"sha":digest,
                       "appearance":preset_profile(root,key,candidate_source,preset_overrides,assets)}
    themes={}
    for key,path in catalog(root,"themes",".json").items():
        raw=path.read_bytes()
        candidate_source=(theme_overrides or {}).get(key,json.loads(raw,object_pairs_hook=unique_pairs))
        themes[key]={"id":key,"source":candidate_source,"sha":deploy.digest(raw),
                     "appearance":resolve_appearance(root,key,assets=assets,theme_override=candidate_source,preset_overrides=preset_overrides)}
    return {"theme": state["theme"], "sha": sha, "source": source, "appearance": appearance,"themeProfiles":themes,
            "preset": profiles[preset_id], "presetProfiles":profiles,
            "presets": list(catalog(root, "presets", ".json")), "components": sorted(COMPONENTS),
            "wallpapers": list(catalog(root, "wallpapers", ".webp")), "catalog": inventory(root)}


def read_snapshot(root, home):
    """Inspect source profiles without decoding every wallpaper on each opening.

    Fixed palettes only need the catalog keys. All edit/preview/deployment paths
    still use the full image validator; wallpaper-derived palettes still decode
    the actual image for their colours.
    """
    state, _, source, sha = session(root, home)
    assets = catalog(root, "wallpapers", ".webp")
    for path in assets.values():
        deploy.require(path.stat().st_size <= 20 * 1024 * 1024, "Oversized wallpaper")
        with path.open("rb") as stream:
            header = stream.read(12)
        deploy.require(header[:4] == b"RIFF" and header[8:12] == b"WEBP", "Invalid WebP wallpaper")
    mode = state.get("palette", "fixed")
    resolved = resolve_appearance(root, state["theme"], mode, state.get("wallpaper"),
                                  assets=assets if mode == "fixed" else None)
    return response(root, state, source, sha, resolved, assets=assets)


@contextmanager
def edit_source(root, home, request, output):
    (state, path, source, sha, edited, resolved), (preset_path, preset_source, preset_sha, preset_edited) = prepare_profiles(root, home, request)
    modified = []
    try:
        for target, before, expected, after in ((path, source, sha, edited), (preset_path, preset_source, preset_sha, preset_edited)):
            raw = target.read_bytes()
            deploy.require(deploy.digest(raw) == expected, "Appearance source changed during validation")
            if before != after:
                mode = stat.S_IMODE(target.stat().st_mode)
                deploy.atomic_bytes(target, (json.dumps(after, indent=2, ensure_ascii=False) + "\n").encode(), mode)
                modified.append((target, raw, mode))
        yield
    except BaseException:
        for target, raw, mode in reversed(modified):
            deploy.atomic_bytes(target, raw, mode)
        raise
    state, _, active_source, active_sha=session(root,home)
    output.update(response(root,state,active_source,active_sha,resolved))


def save(root, home, request, runner=deploy.run_chezmoi):
    output = {}
    deploy.execute(home, None, "apply", root=root, runner=runner,
                   source_edit=edit_source(root, home, request, output))
    return output


def select(root, home, theme, runner=deploy.run_chezmoi):
    theme = identifier(theme)
    deploy.execute(home, None, "apply", root=root, runner=runner, theme=theme, palette="fixed", wallpaper="default")
    state, _, source, sha, _, resolved = prepare(root, home)
    return response(root, state, source, sha, resolved)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("read", "preview", "live-preview", "restore-preview", "restore-files", "save", "refresh", "manage", "select"))
    parser.add_argument("request", nargs="?")
    args = parser.parse_args()
    try:
        home = deploy.safe_live_home()
        if args.action == "restore-files":
            with deploy.lock(deploy.state_path(home)):
                deploy.restore_preview_files(home)
            return 0
        if args.action == "refresh":
            try:
                hot = deploy.refresh_live(home)
            except (ValueError, OSError, subprocess.SubprocessError) as exc:
                log = deploy.state_file(deploy.state_path(home) / "appearance-refresh-error.txt")
                deploy.atomic_bytes(log, (str(exc) + "\n").encode())
                if shutil.which("notify-send"):
                    subprocess.run(["notify-send", "-a", "Settings", "Appearance saved; live refresh failed", str(exc)], check=False)
                raise
            deploy.state_file(deploy.state_path(home) / "appearance-refresh-error.txt").unlink(missing_ok=True)
            # Apply the committed palette to existing terminals even when Apply
            # happened before the last debounced preview was dispatched.
            if not hot:
                from appearance.live_preview import apply
                _, _, _, _, _, resolved = prepare(ROOT, home)
                warning = apply(ROOT, home, resolved)
                if warning and shutil.which("notify-send"):
                    subprocess.run(["notify-send","-a","Settings","Some live appearance values could not be refreshed",warning], check=False)
            if args.request and not hot:
                navigation = json.loads(args.request)
                deploy.require(isinstance(navigation, dict), "Invalid settings navigation")
                subprocess.run(["qs", "ipc", "-c", "personal", "call", "settings", "reopen", json.dumps(navigation)], check=True, timeout=10)
            return 0
        request = json.loads(args.request, object_pairs_hook=unique_pairs) if args.request else None
        previous = None
        if args.action == "restore-preview":
            previous = request
            request = None
        if args.action == "live-preview":
            deploy.require(isinstance(request, dict) and set(request) == {"draft","previous"}, "Invalid live preview request")
            previous = request["previous"]
            request = request["draft"]
        if args.action == "read":
            result = read_snapshot(ROOT, home)
        elif args.action == "select":
            deploy.require(isinstance(request, str), "Missing theme ID")
            result = select(ROOT, home, request)
        elif args.action == "manage":
            deploy.require(request is not None, "Missing catalog request")
            change = manage(ROOT, home, request)
            state, _, source, sha, _, resolved = prepare(ROOT, home)
            result = response(ROOT, state, source, sha, resolved)
            result["catalogChange"] = change
        elif args.action == "save":
            deploy.require(request is not None, "Missing edit request")
            result = save(ROOT, home, request)
        else:
            deploy.require(args.action in ("read", "restore-preview") or request is not None, "Missing preview request")
            (state, theme_path, source, sha, edited, resolved), (preset_path, _, _, preset_edited) = prepare_profiles(ROOT, home, request)
            _, _, active_source, active_sha=session(ROOT,home)
            if args.action=="live-preview":
                # Publish the actual active appearance before preparing the editor-only cards.
                print(json.dumps({"phase":"resolved","appearance":resolved},separators=(",",":")),flush=True)
                overrides={preset_path.stem:preset_edited}
                result={"appearance":resolved,
                        "themeProfiles":{theme_path.stem:{"appearance":resolve_appearance(ROOT,theme_path.stem,theme_override=edited,preset_overrides=overrides)}},
                        "presetProfiles":{preset_path.stem:{"appearance":preset_profile(ROOT,preset_path.stem,preset_edited,overrides)}}}
            else:
                result = response(ROOT,state,edited if theme_path.stem==state["theme"] else active_source,active_sha,resolved,
                                  {preset_path.stem:preset_edited},{theme_path.stem:edited})
        if args.action in ("live-preview", "restore-preview"):
            from appearance.live_preview import apply
            result["previewWarning"] = apply(ROOT, home, resolved, previous,
                                              overlay=args.action=="live-preview", restore=args.action=="restore-preview")
        if args.action not in ("live-preview","restore-preview","preview"):
            result["options"] = installed_options(home)
        print(json.dumps(result, separators=(",", ":")))
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print(json.dumps({"error": str(exc)}))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
