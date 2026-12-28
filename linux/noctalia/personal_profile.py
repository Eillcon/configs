"""Persistent experimental profile; generated appearance, separate GUI state."""
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import shlex
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
import fcntl

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux"))
from noctalia.render import render, resolve_appearance, render_umbriel, foot_config, component
from noctalia.foot_live import refresh as refresh_foot

# Only these Noctalia values are owned by theme selection. Other GUI settings
# (layout, widgets, shortcuts, plugin preferences, history) remain untouched.
STYLE_KEYS = ("thickness", "padding", "widget_spacing", "radius", "radius_top_left",
              "radius_top_right", "background_opacity", "compositor_blur",
              "border_width", "shadow", "capsule_thickness", "concave_edge_corners")
STYLE_PATHS = [("shell", "font_family")] + [("bar", "island", k) for k in STYLE_KEYS]
THEME_PATHS = [("theme", k) for k in ("mode", "source", "custom_palette")]
WALL_PATHS = [("wallpaper", k, "path") for k in ("default", "last")]
GROUP_KEYS = ("fill", "radius", "opacity", "padding", "accordion_duration", "widget_spacing")


def root_path():
    return Path.home() / ".local/share/configs-noctalia-profile"


def profile_env(root):
    return {**os.environ, "NOCTALIA_CONFIG_HOME": str(root / "config"),
            "NOCTALIA_STATE_HOME": str(root / "state"), "NOCTALIA_DATA_HOME": str(root / "data")}


def run(args, env=None):
    subprocess.run(args, env=env, check=True)


def connector_name():
    if os.environ.get("UMBRIEL_OUTPUT"):
        return os.environ["UMBRIEL_OUTPUT"]
    outputs = [p.parent.name.split("-", 1)[1] for p in Path("/sys/class/drm").glob("card*-*/status")
               if p.read_text().strip() == "connected"]
    if len(outputs) != 1:
        raise ValueError("Expected one connected output; set UMBRIEL_OUTPUT")
    return outputs[0]


def safe_write(path, data):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        temporary = Path(f.name)
        try:
            f.write(data if isinstance(data, bytes) else data.encode())
            f.flush()
            os.fsync(f.fileno())
            os.replace(temporary, path)
        finally:
            temporary.unlink(missing_ok=True)


def marker(root):
    return json.loads((root / "profile.json").read_text())


def save_marker(root, data):
    safe_write(root / "profile.json", json.dumps(data, indent=2) + "\n")


@contextmanager
def profile_lock(root):
    root.parent.mkdir(parents=True, exist_ok=True)
    with (root.parent / ".configs-noctalia-profile.lock").open("a") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


PICKER_ID = "eillcon/theme-picker"
LEGACY_PICKER_ACTION = f"spawn noctalia msg panel-toggle {PICKER_ID}:picker"
PICKER_SUBMAP = "personal-theme-picker"
PICKER_ACTION = f"submap {PICKER_SUBMAP}"
PICKER_MARKER = Path("picker.enabled")
PICKER_LAYER_VERSION = "layer-v1"


def terminal_picker(root):
    return ("spawn foot -c " + shlex.quote(str(root / "wm/foot.ini")) +
            " python3 " + shlex.quote(str(ROOT / "linux/noctalia/personal_profile.py")) + " choose")


def picker_bindings(wm, root):
    """Migrate the known generated picker and add only its modal bindings."""
    bindings = tomllib.loads(wm)["keybinds"]
    current = bindings["Super+T"]["action"]
    if current not in (terminal_picker(root), LEGACY_PICKER_ACTION, PICKER_ACTION,
                       "spawn noctalia msg settings-toggle appearance"):
        raise ValueError("Super+T has a custom binding; refusing to overwrite it")
    wm = wm.replace("action = " + json.dumps(current),
                    "action = " + json.dumps(PICKER_ACTION), 1)
    prefix = f"submap[{PICKER_SUBMAP}],"
    changes = {}
    for chord, event in (("Left", "left"), ("Right", "right"),
                         ("Return", "apply"), ("KP_Enter", "apply")):
        changes[prefix + chord] = {
            "action": f"spawn noctalia msg plugin {PICKER_ID}:picker all {event}",
            "repeat": event != "apply",
        }
    for chord in ("Escape", "Super+T"):
        changes[prefix + chord] = {"action": "submap reset", "repeat": False}
    lines = []
    for key, value in changes.items():
        if key in bindings:
            if bindings[key] != value:
                raise ValueError(f"Custom theme submap binding: {key}")
        else:
            repeat = str(value["repeat"]).lower()
            lines.append(f'{json.dumps(key)} = {{ action = {json.dumps(value["action"])}, repeat = {repeat} }}')
    if lines:
        if "[keybinds]\n" not in wm:
            raise ValueError("Cannot safely insert modal shortcuts")
        wm = wm.replace("[keybinds]\n", "[keybinds]\n" + "\n".join(lines) + "\n", 1)
    result = tomllib.loads(wm)["keybinds"]
    if result["Super+T"]["action"] != PICKER_ACTION or any(result[key] != val for key, val in changes.items()):
        raise ValueError("Cannot safely update picker bindings")
    return wm


def generated(root, theme, palette, connector):
    resolved = resolve_appearance(ROOT, theme, palette)
    cfg, colors = render(resolved, native_wallpaper=True)
    payload = json.dumps(colors, indent=2) + "\n"
    # Select a new immutable palette name on each changed palette, so the native
    # theme service cannot mistake a rewritten file for the previous selection.
    palette_id = f"personal-{theme}-{hashlib.sha256(payload.encode()).hexdigest()[:12]}"
    cfg = cfg.replace('custom_palette = "personal"', f'custom_palette = "{palette_id}"')
    wm = render_umbriel(resolved, connector, root / "wm")
    picker_marker = root / PICKER_MARKER
    if picker_marker.is_file() and picker_marker.read_text().strip() == PICKER_LAYER_VERSION:
        wm = picker_bindings(wm, root)
    else:
        action = LEGACY_PICKER_ACTION if picker_marker.is_file() else terminal_picker(root)
        wm = wm.replace('action = "spawn noctalia msg settings-toggle appearance"',
                        "action = " + json.dumps(action), 1)
    tomllib.loads(wm)
    return {
        Path("config/noctalia/config.toml"): cfg,
        Path(f"config/noctalia/palettes/{palette_id}.json"): payload,
        Path("wm/umbriel.toml"): wm,
        Path("wm/foot.ini"): foot_config(resolved),
    }, palette_id, str(ROOT / "linux/appearance/wallpapers" / (resolved["wallpaperId"] + ".webp"))


def present(doc, path):
    for key in path:
        if not hasattr(doc, "get") or key not in doc:
            return False
        doc = doc[key]
    return True


def remove_path(doc, path):
    parent = doc
    for key in path[:-1]:
        if not hasattr(parent, "get") or key not in parent:
            return False
        parent = parent[key]
    if hasattr(parent, "get") and path[-1] in parent:
        del parent[path[-1]]
        return True
    return False


def group_overrides(doc):
    bar = doc.get("bar", {}).get("island", {})
    return [g for g in bar.get("capsule_group", []) if hasattr(g, "get") and g.get("id") in ("work", "activity", "status")]


def style_conflicts(doc):
    return [p for p in STYLE_PATHS if present(doc, p)] + [
        ("bar", "island", "capsule_group", str(g["id"]), key)
        for g in group_overrides(doc) for key in GROUP_KEYS if key in g]


def clear_appearance_overrides(text, generated_config):
    """Only reset theme-owned values; preserve comments, group membership and other settings."""
    import tomlkit
    doc = tomlkit.parse(text)
    for p in STYLE_PATHS + THEME_PATHS + WALL_PATHS:
        remove_path(doc, p)
    for name in list(doc.get("wallpaper", {}).get("monitors", {})):
        remove_path(doc, ("wallpaper", "monitors", name, "path"))
    # The GUI may store the entire capsule group array; keep its member list
    # and nonvisual values while mapping style fields for the known group IDs.
    groups = {g["id"]: g for g in generated_config["bar"]["island"]["capsule_group"]}
    for group in group_overrides(doc):
        for key in GROUP_KEYS:
            if key in groups[group["id"]]:
                group[key] = groups[group["id"]][key]
    return tomlkit.dumps(doc)


def check_versions():
    import re
    for name, version in (("noctalia", "5.8.0"), ("umbriel", "1.1.0")):
        actual = subprocess.check_output([name, "--version"], text=True)
        if not re.search(r"(?<![0-9])" + re.escape(version) + r"(?![0-9])", actual):
            raise ValueError(f"Expected {name} {version}; got {actual.strip()}")


def validate_candidate(root, files, settings=None):
    check_versions()
    # Keep Umbriel and Foot outside Noctalia's autoloaded TOML directory.
    with tempfile.TemporaryDirectory(prefix="configs-noctalia-validate-", dir=root.parent) as td:
        tmp = Path(td)
        for directory in ("config", "state", "data"):
            (tmp / directory).mkdir(mode=0o700)
        if (root / "config").exists():
            shutil.copytree(root / "config", tmp / "config", dirs_exist_ok=True)
        for path, data in files.items():
            safe_write(tmp / path, data)
        if settings is not None:
            safe_write(tmp / "state/noctalia/settings.toml", settings)
        run(["noctalia", "config", "validate"], profile_env(tmp))
        run(["umbriel", "config", "validate", "-c", str(tmp / "wm/umbriel.toml")])


def publish(root, files):
    # Retain last pre-change bytes, not private runtime state/history. Each
    # replacement is atomic; on error restore all files already touched.
    old = {path: (root / path).read_bytes() if (root / path).exists() else None for path in files}
    try:
        for path, data in files.items():
            safe_write(root / path, data)
    except BaseException:
        restore(root, old)
        raise
    return old


def restore(root, old):
    for path, data in old.items():
        if data is None:
            (root / path).unlink(missing_ok=True)
        else:
            safe_write(root / path, data)


def settings_text(root):
    path = root / "state/noctalia/settings.toml"
    return path.read_text() if path.exists() else None


def apply_offline(root, spec, connector):
    # Called only before spawning the compositor, or during first enable.
    files, _, _ = generated(root, spec["theme"], spec["palette"], connector)
    settings = settings_text(root)
    updated = clear_appearance_overrides(settings, tomllib.loads(files[Path("config/noctalia/config.toml")])) if settings is not None else None
    validate_candidate(root, files, updated)
    if updated is not None and updated != settings:
        import time
        safe_write(root / "backups" / f"settings-{time.time_ns()}.toml", settings)
        files[Path("state/noctalia/settings.toml")] = updated
    active = {"theme": spec["theme"], "palette": spec["palette"], "connector": connector}
    files[Path("profile.json")] = json.dumps(active, indent=2) + "\n"
    publish(root, files)


def active_session(root):
    return (os.environ.get("NOCTALIA_CONFIG_HOME") == str(root / "config")
            and bool(os.environ.get("WAYLAND_DISPLAY")) and bool(os.environ.get("UMBRIEL_SOCKET")))


def live_switch(root, theme, palette):
    """Use native IPC for mutable palette and wallpaper state; never rewrite live settings.toml."""
    spec = marker(root)
    settings = settings_text(root)
    if style_conflicts(tomllib.loads(settings or "")):
        raise ValueError("GUI appearance overrides exist; queue the theme instead to reset only theme-owned overrides at next login")
    files, name, wallpaper = generated(root, theme, palette, spec["connector"])
    _, old_name, old_wallpaper = generated(root, spec["theme"], spec["palette"], spec["connector"])
    validate_candidate(root, files, settings)
    old = publish(root, files)
    try:
        run(["umbriel", "msg", "config-reload"])
        run(["noctalia", "msg", "config-reload"])
        run(["noctalia", "msg", "theme-mode-set", "dark"])
        run(["noctalia", "msg", "color-scheme-set", "custom", name])
        run(["noctalia", "msg", "wallpaper-set", wallpaper])
        save_marker(root, {"theme": theme, "palette": palette, "connector": spec["connector"]})
    except BaseException:
        restore(root, old)
        for cmd in (["umbriel", "msg", "config-reload"], ["noctalia", "msg", "config-reload"],
                    ["noctalia", "msg", "color-scheme-set", "custom", old_name],
                    ["noctalia", "msg", "wallpaper-set", old_wallpaper]):
            subprocess.run(cmd, check=False)
        raise
    # A terminal can close while changing themes; a failed best-effort color
    # update must not undo an otherwise successful desktop theme transaction.
    report_foot(root)


def refresh_panel(root):
    if not active_session(root):
        raise ValueError("Refresh the panel inside the persistent desktop session")
    cancel_preview(root)
    spec = marker(root)
    settings = settings_text(root)
    doc = tomllib.loads(settings or "")
    bar = doc.get("bar", {}).get("island", {})
    if style_conflicts(doc) or any(key in bar for key in ("start", "center", "end", "capsule_group", "margin_ends", "margin_edge")):
        raise ValueError("Existing GUI bar overrides would mask the new layout; not overwriting them")
    files, _, _ = generated(root, spec["theme"], spec["palette"], spec["connector"])
    validate_candidate(root, files, settings)
    config_files = {path: data for path, data in files.items() if path.parts[0] == "config"}
    old = publish(root, config_files)
    try:
        run(["noctalia", "msg", "config-reload"])
    except BaseException:
        restore(root, old)
        subprocess.run(["noctalia", "msg", "config-reload"], check=False)
        raise
    print("Panel refreshed. Your selected theme and keybindings are unchanged.")


def report_foot(root, appearance=None, quiet=False):
    try:
        count, failed = refresh_foot(root / "wm/foot.ini", appearance=appearance)
        if not quiet:
            print(f"Updated {count} open Foot window(s); {failed} unavailable.")
    except (OSError, ValueError) as exc:
        print(f"Foot live refresh unavailable: {exc}", file=sys.stderr)


def queue(root, theme, palette):
    resolve_appearance(ROOT, theme, palette)  # Validate before staging.
    spec = marker(root)
    spec["pending"] = {"theme": theme, "palette": palette}
    save_marker(root, spec)
    print(f"{theme} queued for next login. Log out and back in to apply.")


def catalog(root):
    spec = marker(root)
    themes = []
    for path in sorted((ROOT / "linux/appearance/themes").glob("*.json")):
        resolved = resolve_appearance(ROOT, path.stem, "fixed")
        colors = component(resolved, "panel")["colors"]
        themes.append({
            "id": path.stem, "name": resolved["name"],
            "wallpaper": str(ROOT / "linux/appearance/wallpapers" / (resolved["wallpaperId"] + ".webp")),
            "colors": [colors[k] for k in ("background", "surface", "accent", "text", "blue")],
        })
    return {"active": spec["theme"], "pending": spec.get("pending", {}).get("theme", ""),
            "themes": themes}


def apply_picker(root, theme):
    if not active_session(root):
        raise ValueError("Graphical picker requires the persistent session")
    if style_conflicts(tomllib.loads(settings_text(root) or "")):
        queue(root, theme, "fixed")
    else:
        live_switch(root, theme, "fixed")
        print(f"Applied {theme}")


PREVIEW_RECORD = Path("preview.json")


def preview_record(root):
    path = root / PREVIEW_RECORD
    return json.loads(path.read_text()) if path.is_file() else None


def preview_paths(connector):
    # Exact state fields touched by native color-scheme-set custom and
    # wallpaper-set <connector> <path> in Noctalia 5.8.0.
    return [("theme", "source"), ("theme", "custom_palette"),
            ("wallpaper", "last", "path"), ("wallpaper", "monitors", connector, "path")]


def begin_preview(root):
    if not active_session(root):
        raise ValueError("Preview requires the persistent session")
    cancel_preview(root)
    data = catalog(root)
    spec = marker(root)
    connector = spec["connector"]
    scheme = subprocess.check_output(["noctalia", "msg", "color-scheme-get"], text=True, timeout=5).strip().split(maxsplit=1)
    wallpaper = subprocess.check_output(["noctalia", "msg", "wallpaper-get", connector], text=True, timeout=5).strip()
    if len(scheme) != 2 or scheme[0] not in ("builtin", "wallpaper", "community", "custom"):
        raise ValueError("Cannot capture the currently applied color scheme")
    if not Path(wallpaper).is_file():
        raise ValueError("Cannot safely preview: the original wallpaper is unavailable")
    settings = tomllib.loads(settings_text(root) or "")
    original = []
    for path in preview_paths(connector):
        if present(settings, path):
            value = settings
            for key in path:
                value = value[key]
            original.append({"path": path, "value": value})
    token = secrets.token_hex(16)
    safe_write(root / PREVIEW_RECORD, json.dumps({
        "token": token, "profile": spec, "scheme": scheme, "wallpaper": wallpaper,
        "original": original, "changed": False,
    }))
    data["token"] = token
    return data


def preview_ipc(*args):
    # A preview operation has a short bounded IPC timeout. Suppress "ok"
    # responses so begin-preview can always return machine-readable JSON.
    subprocess.run(["noctalia", "msg", *args], check=True, timeout=5, stdout=subprocess.DEVNULL)


def preview_theme(root, token, theme):
    if not active_session(root):
        raise ValueError("Preview requires the persistent session")
    record = preview_record(root)
    if not record or record["token"] != token:
        return  # A delayed request must never outlive its picker.
    if marker(root) != record["profile"]:
        (root / PREVIEW_RECORD).unlink()
        return
    if record.get("previewed") == theme:
        return
    files, palette_id, wallpaper = generated(root, theme, "fixed", record["profile"]["connector"])
    palette_path = Path(f"config/noctalia/palettes/{palette_id}.json")
    # Cache the validated resolver's immutable palette, never overwrite the
    # canonical WM/Foot/config files or change profile.json during browsing.
    safe_write(root / palette_path, files[palette_path])
    record["changed"] = True
    safe_write(root / PREVIEW_RECORD, json.dumps(record))
    try:
        if theme == record["profile"]["theme"]:
            preview_ipc("wallpaper-set", record["profile"]["connector"], record["wallpaper"])
            preview_ipc("color-scheme-set", *record["scheme"])
            report_foot(root, quiet=True)
        else:
            preview_ipc("wallpaper-set", record["profile"]["connector"], wallpaper)
            preview_ipc("color-scheme-set", "custom", palette_id)
            report_foot(root, files[Path("wm/foot.ini")], quiet=True)
        record["previewed"] = theme
        safe_write(root / PREVIEW_RECORD, json.dumps(record))
    except BaseException:
        cancel_preview(root, token)
        raise


def cancel_preview(root, token=None):
    record = preview_record(root)
    if not record or (token is not None and token != record["token"]):
        return
    if record["changed"] and marker(root) == record["profile"]:
        if not active_session(root):
            raise ValueError("Restore the preview at next login or from the persistent session")
        preview_ipc("wallpaper-set", record["profile"]["connector"], record["wallpaper"])
        preview_ipc("color-scheme-set", *record["scheme"])
        report_foot(root, quiet=True)
    (root / PREVIEW_RECORD).unlink(missing_ok=True)


def recover_preview_offline(root):
    """After a crash/logout, repair only preview-owned persisted override keys."""
    record = preview_record(root)
    if not record:
        return
    if record["changed"] and marker(root) == record["profile"]:
        import tomlkit
        settings = settings_text(root)
        doc = tomlkit.parse(settings or "")
        for path in preview_paths(record["profile"]["connector"]):
            remove_path(doc, path)
        for entry in record["original"]:
            parent = doc
            for key in entry["path"][:-1]:
                if key not in parent:
                    parent[key] = tomlkit.table()
                parent = parent[key]
            parent[entry["path"][-1]] = entry["value"]
        if settings is not None:
            safe_write(root / "backups" / f"preview-recovery-{time.time_ns()}.toml", settings)
        safe_write(root / "state/noctalia/settings.toml", tomlkit.dumps(doc))
    (root / PREVIEW_RECORD).unlink(missing_ok=True)


def commit_preview(root, token, theme):
    record = preview_record(root)
    if not record or record["token"] != token:
        raise ValueError("Preview expired; reopen the theme picker")
    if not active_session(root):
        raise ValueError("Theme selection requires the persistent session")
    if style_conflicts(tomllib.loads(settings_text(root) or "")):
        cancel_preview(root, token)
        queue(root, theme, "fixed")
        return
    # live_switch provides the full validated transaction, including
    # theme-specific geometry. Restore the preview snapshot on failure.
    try:
        live_switch(root, theme, "fixed")
    except BaseException:
        cancel_preview(root, token)
        raise
    (root / PREVIEW_RECORD).unlink(missing_ok=True)
    print(f"Applied {theme}")


def install_picker(root):
    if not active_session(root):
        raise ValueError("Install the picker inside the persistent desktop session")
    check_versions()
    source = ROOT / "linux/noctalia/plugins/theme-picker"
    dest = Path("data/noctalia/plugins/theme-picker")
    wm_path = Path("wm/umbriel.toml")
    wm = (root / wm_path).read_text()
    new_wm = picker_bindings(wm, root)
    with tempfile.TemporaryDirectory(dir=root.parent) as td:
        candidate = Path(td) / "umbriel.toml"
        safe_write(candidate, new_wm)
        run(["umbriel", "config", "validate", "-c", str(candidate)])
    manifest = (source / "plugin.toml").read_text()
    script = (source / "panel.luau").read_text().replace(
        'noctalia.expandPath("~/configs/linux/noctalia/personal_profile.py")',
        json.dumps(str(ROOT / "linux/noctalia/personal_profile.py"), ensure_ascii=False), 1)
    old = publish(root, {dest / "plugin.toml": manifest, dest / "panel.luau": script,
                         dest / "controller.luau": (source / "controller.luau").read_text()})
    try:
        run(["noctalia", "msg", "config-reload"])
        run(["noctalia", "msg", "plugins", "enable", PICKER_ID])
        # Native enable is asynchronous (even for local plugins). Wait for
        # the actual enabled registry listing before changing the keybinding.
        deadline = time.monotonic() + 45
        while True:
            listing = subprocess.check_output(["noctalia", "msg", "plugins", "list"], text=True, timeout=5)
            if any(line.startswith(PICKER_ID + " ") and " enabled" in line
                   and " incompatible" not in line for line in listing.splitlines()):
                break
            if time.monotonic() >= deadline:
                raise ValueError("Noctalia did not confirm an enabled, compatible theme picker")
            time.sleep(0.25)
        old.update(publish(root, {wm_path: new_wm, PICKER_MARKER: PICKER_LAYER_VERSION + "\n"}))
        run(["umbriel", "msg", "config-reload"])
    except BaseException:
        restore(root, old)
        subprocess.run(["noctalia", "msg", "config-reload"], check=False)
        subprocess.run(["umbriel", "msg", "config-reload"], check=False)
        raise
    print("Graphical theme picker installed. Press Super+T.")


def choose(root):
    themes = sorted(p.stem for p in (ROOT / "linux/appearance/themes").glob("*.json"))
    for i, name in enumerate(themes, 1):
        print(f"{i}. {name}")
    raw = input("Choose a theme (Enter cancels): ").strip()
    if not raw:
        return
    if not raw.isdigit() or not 1 <= int(raw) <= len(themes):
        raise ValueError("Invalid selection")
    theme = themes[int(raw) - 1]
    if active_session(root):
        try:
            live_switch(root, theme, "fixed")
            print(f"Applied {theme}")
        except ValueError as exc:
            print(exc)
            queue(root, theme, "fixed")
    else:
        queue(root, theme, "fixed")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="command", required=True)
    for name in ("enable", "select"):
        a = sub.add_parser(name)
        a.add_argument("theme", nargs="?", default="f40")
        a.add_argument("--palette", choices=("fixed", "wallpaper"), default="fixed")
        if name == "select":
            a.add_argument("--live", action="store_true", help="try native live reload inside persistent session")
    a = sub.add_parser("launch")
    a.add_argument("--connector", required=True)
    sub.add_parser("status")
    sub.add_parser("refresh-terminal")
    sub.add_parser("refresh-panel")
    sub.add_parser("choose")
    sub.add_parser("catalog")
    sub.add_parser("install-picker")
    a = sub.add_parser("apply-picker")
    a.add_argument("theme")
    sub.add_parser("begin-preview")
    for name in ("preview-picker", "commit-preview"):
        a = sub.add_parser(name)
        a.add_argument("token")
        a.add_argument("theme")
    a = sub.add_parser("cancel-preview")
    a.add_argument("token", nargs="?")
    args = p.parse_args()
    if os.getuid() == 0:
        p.error("Run as your normal user")
    os.umask(0o077)
    root = root_path()
    with profile_lock(root):
        if args.command == "enable":
            if root.exists():
                raise ValueError("Profile already exists; use select")
            # A complete validated profile is published before enabling startup.
            root.mkdir(mode=0o700)
            for directory in ("config", "state", "data", "wm"):
                (root / directory).mkdir(mode=0o700)
            try:
                apply_offline(root, {"theme": args.theme, "palette": args.palette}, connector_name())
            except BaseException:
                shutil.rmtree(root)
                raise
            print("Persistent profile enabled. Log out and back in.")
        elif args.command == "status":
            print(json.dumps(marker(root), indent=2))
        elif args.command == "catalog":
            print(json.dumps(catalog(root)))
        elif args.command == "begin-preview":
            print(json.dumps(begin_preview(root)))
        elif args.command == "preview-picker":
            preview_theme(root, args.token, args.theme)
        elif args.command == "commit-preview":
            commit_preview(root, args.token, args.theme)
        elif args.command == "cancel-preview":
            cancel_preview(root, args.token)
        elif args.command == "install-picker":
            cancel_preview(root)
            install_picker(root)
        elif args.command == "apply-picker":
            if active_session(root):
                cancel_preview(root)
            apply_picker(root, args.theme)
        elif args.command == "refresh-panel":
            refresh_panel(root)
        elif args.command == "refresh-terminal":
            if not active_session(root):
                raise ValueError("Terminal refresh requires the persistent session")
            report_foot(root)
        elif args.command == "select":
            if active_session(root):
                cancel_preview(root)
            if args.live:
                if not active_session(root):
                    raise ValueError("Live switch requires the persistent session")
                live_switch(root, args.theme, args.palette)
                print(f"Applied {args.theme}")
            else:
                queue(root, args.theme, args.palette)
        elif args.command == "choose":
            try:
                if active_session(root):
                    cancel_preview(root)
                choose(root)
            except (ValueError, subprocess.CalledProcessError) as exc:
                print(exc)
                input("Press Enter to close.")
        elif args.command == "launch":
            recover_preview_offline(root)
            spec = marker(root)
            if spec["connector"] != args.connector and "pending" not in spec:
                raise ValueError("Output changed; select the same theme again to regenerate for the new connector")
            if "pending" in spec:
                try:
                    apply_offline(root, spec["pending"], args.connector)
                except (ValueError, OSError, subprocess.CalledProcessError) as exc:
                    if spec["connector"] != args.connector:
                        raise
                    print(f"Pending theme failed: {exc}; retaining previous profile", file=sys.stderr)
            run(["noctalia", "config", "validate"], profile_env(root))
            run(["umbriel", "config", "validate", "-c", str(root / "wm/umbriel.toml")])
    # Release profile lock while the compositor is running so its theme picker can work.
    if args.command == "launch":
        run(["umbriel", "-c", str(root / "wm/umbriel.toml")], profile_env(root))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        print(f"Profile error: {exc}", file=sys.stderr)
        raise SystemExit(1)
