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
    deploy.require(isinstance(changes, list) and len(changes) <= 512, "Invalid edit list")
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


def prepare(root, home, request=None):
    state, path, source, sha = session(root, home)
    if request is None:
        changes = []
    else:
        deploy.require(isinstance(request, dict) and set(request) == {"theme", "sha", "changes"},
                       "Invalid editor request")
        deploy.require(request["theme"] == state["theme"] and request["sha"] == sha,
                       "Active theme or source changed; reopen settings")
        changes = request["changes"]
    edited = candidate(source, changes)
    # Validate fixed colours even when the active palette is wallpaper-derived.
    fixed = resolve_appearance(root, state["theme"], theme_override=edited)
    resolved = fixed if state.get("palette", "fixed") == "fixed" and not state.get("wallpaper") else resolve_appearance(
        root, state["theme"], state.get("palette", "fixed"), state.get("wallpaper"), theme_override=edited)
    return state, path, source, sha, edited, resolved


def response(root, state, source, sha, appearance):
    return {"theme": state["theme"], "sha": sha, "source": source, "appearance": appearance,
            "presets": list(catalog(root, "presets", ".json")), "components": sorted(COMPONENTS), "wallpapers": list(catalog(root, "wallpapers", ".webp")), "catalog": inventory(root)}


@contextmanager
def edit_source(root, home, request, output):
    # Invoked inside the same deployment lock as file preflight/apply/rollback.
    state, path, source, sha, edited, resolved = prepare(root, home, request)
    raw = path.read_bytes()
    deploy.require(deploy.digest(raw) == sha, "Theme source changed during validation")
    mode = stat.S_IMODE(path.stat().st_mode)
    changed = edited != source
    if changed:
        deploy.atomic_bytes(path, (json.dumps(edited, indent=2, ensure_ascii=False) + "\n").encode(), mode)
    try:
        yield
    except BaseException:
        if changed:
            deploy.atomic_bytes(path, raw, mode)
        raise
    output.update(response(root, state, edited, deploy.digest(path.read_bytes()), resolved))


def save(root, home, request, runner=deploy.run_chezmoi):
    output = {}
    deploy.execute(home, None, "apply", root=root, runner=runner,
                   source_edit=edit_source(root, home, request, output))
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("read", "preview", "live-preview", "restore-preview", "save", "refresh", "manage"))
    parser.add_argument("request", nargs="?")
    args = parser.parse_args()
    try:
        home = deploy.safe_live_home()
        if args.action == "refresh":
            try:
                deploy.refresh_live(home)
            except (ValueError, OSError, subprocess.SubprocessError) as exc:
                log = deploy.state_file(deploy.state_path(home) / "appearance-refresh-error.txt")
                deploy.atomic_bytes(log, (str(exc) + "\n").encode())
                if shutil.which("notify-send"):
                    subprocess.run(["notify-send", "-a", "Settings", "Appearance saved; live refresh failed", str(exc)], check=False)
                raise
            deploy.state_file(deploy.state_path(home) / "appearance-refresh-error.txt").unlink(missing_ok=True)
            return 0
        request = json.loads(args.request, object_pairs_hook=unique_pairs) if args.request else None
        previous = None
        if args.action == "live-preview":
            deploy.require(isinstance(request, dict) and set(request) == {"draft","previous"}, "Invalid live preview request")
            previous = request["previous"]
            request = request["draft"]
        if args.action == "manage":
            deploy.require(request is not None, "Missing catalog request")
            manage(ROOT, home, request)
            state, _, source, sha, _, resolved = prepare(ROOT, home)
            result = response(ROOT, state, source, sha, resolved)
        elif args.action == "save":
            deploy.require(request is not None, "Missing edit request")
            result = save(ROOT, home, request)
        else:
            deploy.require(args.action in ("read", "restore-preview") or request is not None, "Missing preview request")
            state, _, source, sha, edited, resolved = prepare(ROOT, home, request)
            result = response(ROOT, state, edited if request is not None else source, sha, resolved)
        if args.action in ("live-preview", "restore-preview"):
            from appearance.live_preview import apply
            result["previewWarning"] = apply(ROOT, home, resolved, previous)
        result["options"] = installed_options(home)
        print(json.dumps(result, separators=(",", ":")))
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print(json.dumps({"error": str(exc)}))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
