"""Transactional Chezmoi deployment for the selected hardware profile."""
import argparse
import base64
import configparser
from contextlib import contextmanager, nullcontext
import fcntl
import hashlib
import json
import os
import pwd
import tomllib
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import uuid

from resolve import ROOT, require, resolve
from targets import collect, stage, target_parts

STATE_DIR = ".configs-rework-state"


def digest(content):
    return hashlib.sha256(content).hexdigest()


def safe_home(value):
    home = Path(value).absolute()
    require(home == home.resolve() and home.is_dir(), "Use an existing nonsymlink test home")
    real = Path.home().resolve()
    require(home != real and home not in real.parents and real not in home.parents, "Stage 2 cannot deploy to your real home")
    require(home.stat().st_uid == os.getuid() and stat.S_IMODE(home.stat().st_mode) == 0o700,
            "Test home must be owned by you and mode 0700 (mktemp -d)")
    require(os.geteuid() != 0, "Do not run as root")
    return home



def safe_live_home(profile=None):
    """Validate the actual unprivileged account home and matching hardware profile."""
    require(os.geteuid() != 0, "Do not run as root")
    home = Path.home().absolute()
    account = Path(pwd.getpwuid(os.getuid()).pw_dir)
    require(home == account and home == home.resolve() and home.is_dir(),
            "HOME must be the actual nonsymlink account home")
    require(home.stat().st_uid == os.getuid() and not (stat.S_IMODE(home.stat().st_mode) & 0o022),
            "Home must be user-owned and not group/world writable")
    for variable, suffix in (("XDG_CONFIG_HOME", ".config"), ("XDG_DATA_HOME", ".local/share")):
        value = os.environ.get(variable)
        require(not value or Path(value) == home / suffix, f"Nonstandard {variable} is not yet supported")
    from install import is_vm, detect_profile
    virtual = is_vm()
    selected = profile or (read_json(state_path(home) / "state.json", {}) or {}).get("profile") or detect_profile(virtual)
    require(selected in ("vm", "laptop", "desktop") and (selected == "vm") == virtual,
            "Deployment profile must match detected virtualization")
    return home


def safe_target(home, target):
    parts = target_parts(target)
    current = home
    for i, part in enumerate(parts):
        current = current / part
        require(not current.is_symlink(), f"Symlink destination: {current}")
        if current.exists():
            require(current.stat().st_uid == os.getuid(), f"Not owned by current user: {current}")
            if i == len(parts) - 1:
                require(current.is_file() and current.stat().st_nlink == 1,
                        f"Not an independent regular file: {current}")
            else:
                require(current.is_dir(), f"Not a directory: {current}")
    return current


def state_path(home, create=False):
    path = home / STATE_DIR
    require(not path.is_symlink(), "Symlink deployment state")
    if create:
        path.mkdir(mode=0o700, exist_ok=True)
    if path.exists():
        require(path.is_dir() and path.stat().st_uid == os.getuid() and
                stat.S_IMODE(path.stat().st_mode) == 0o700, "Unsafe deployment state directory")
    return path


def state_file(path):
    require(not path.is_symlink(), f"Symlink state file: {path}")
    if path.exists():
        require(path.is_file() and path.stat().st_nlink == 1 and
                path.stat().st_uid == os.getuid(), f"Unsafe state file: {path}")
    return path


def read_json(path, default=None):
    state_file(path)
    return json.loads(path.read_text()) if path.exists() else default


def atomic_bytes(path, content, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temp = tempfile.mkstemp(dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as stream:
            os.fchmod(stream.fileno(), mode)
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temp, path)
    finally:
        Path(temp).unlink(missing_ok=True)


def atomic_json(path, value):
    atomic_bytes(state_file(path), (json.dumps(value, indent=2, sort_keys=True) + "\n").encode())


@contextmanager
def lock(directory):
    path = state_file(directory / "lock")
    fd = os.open(path, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield
    finally:
        os.close(fd)


# Only explicitly rendered appearance files may be overlaid in a live preview.
PREVIEW_TARGETS = {".config/starship.toml", ".config/foot/foot.ini", ".config/yazi/theme.toml", ".config/zed/themes/personal-desktop.json"}

def preview_journal(home):
    return state_file(state_path(home) / "appearance-preview.json")

def restore_preview_files(home):
    """Called with deployment lock held. Refuse to overwrite unrelated edits."""
    journal = preview_journal(home)
    entries = read_json(journal, {})
    require(isinstance(entries, dict) and set(entries) <= PREVIEW_TARGETS, "Invalid appearance preview journal")
    for target, entry in entries.items():
        path = safe_target(home, target)
        original = base64.b64decode(entry["data"], validate=True)
        require(path.exists() and digest(path.read_bytes()) in {digest(original), *entry["hashes"]},
                f"Preview target changed externally: {target}; review {journal} before restoring")
    for target, entry in entries.items():
        path = safe_target(home, target)
        original = base64.b64decode(entry["data"], validate=True)
        if path.read_bytes() != original:
            atomic_bytes(path, original, entry["mode"])
    journal.unlink(missing_ok=True)

def overlay_preview_files(home, rendered):
    """Apply temporary managed app bytes; preserve the committed deployment hashes."""
    require(set(rendered) <= PREVIEW_TARGETS, "Invalid preview target")
    directory = state_path(home)
    with lock(directory):
        require(not state_file(directory / "pending.json").exists(), "Interrupted deployment; recover first")
        saved = read_json(directory / "state.json") or {}
        journal = preview_journal(home)
        entries = read_json(journal, {})
        require(isinstance(entries, dict) and set(entries) <= PREVIEW_TARGETS, "Invalid appearance preview journal")
        warnings = []
        for target, data in rendered.items():
            path = safe_target(home, target)
            if not path.exists():
                warnings.append(f"Preview file absent: {target}")
                continue
            current = path.read_bytes()
            actual = digest(current)
            entry = entries.get(target)
            if entry is None:
                if actual != saved.get("hashes", {}).get(target):
                    warnings.append(f"Local change protected: {target}")
                    continue
                if current == data:
                    continue
                entry = {"data":base64.b64encode(current).decode(), "mode":stat.S_IMODE(path.stat().st_mode), "hashes":[]}
            elif actual not in {digest(base64.b64decode(entry["data"], validate=True)), *entry["hashes"]}:
                warnings.append(f"Local change protected: {target}")
                continue
            if current == data:
                continue
            new_hash = digest(data)
            # Journal both transition endpoints before replacing a file, so a crash is recoverable.
            entry["hashes"] = [actual, new_hash]
            entries[target] = entry
            atomic_json(journal, entries)
            atomic_bytes(path, data, entry["mode"])
            entry["hashes"] = [new_hash]
            atomic_json(journal, entries)
        return warnings


def snapshot(home, targets, state):
    files, directories = {}, {}
    for target in sorted(targets):
        p = safe_target(home, target)
        files[target] = ({"data": base64.b64encode(p.read_bytes()).decode(),
                          "mode": stat.S_IMODE(p.stat().st_mode)} if p.exists() else None)
        for parent in p.parents:
            if parent == home:
                break
            rel = parent.relative_to(home).as_posix()
            directories[rel] = stat.S_IMODE(parent.stat().st_mode) if parent.exists() else None
    return {"files": files, "directories": directories, "state": state}


def rollback(home, directory, before):
    # Never follow a symlink, remove a directory recursively, or delete unrelated files.
    for target, original in before["files"].items():
        path = safe_target(home, target)
        if original is None:
            path.unlink(missing_ok=True)
        else:
            atomic_bytes(path, base64.b64decode(original["data"], validate=True), original["mode"])
    for rel, mode in sorted(before["directories"].items(), key=lambda x: -x[0].count("/")):
        # These are parents of validated paths only; do not follow links on recovery.
        require(any(t.startswith(rel + "/") for t in before["files"]), "Invalid journal directory")
        path = home / rel
        require(not path.is_symlink(), f"Symlink recovery directory: {path}")
        if mode is None:
            if path.exists():
                try:
                    path.rmdir()
                except OSError:
                    # A newly created directory containing unrelated data is retained.
                    if not any(path.iterdir()):
                        raise
        else:
            path.chmod(mode)
    saved = state_file(directory / "state.json")
    if before["state"] is None:
        saved.unlink(missing_ok=True)
    else:
        atomic_json(saved, before["state"])
    (directory / "pending.json").unlink()
    print("Previous file contents and selection state restored.", file=sys.stderr)


def preflight(home, targets, saved, replace=False):
    old = (saved or {}).get("hashes", {})
    for target, (_, content) in targets.items():
        p = safe_target(home, target)
        if p.exists():
            actual = digest(p.read_bytes())
            require(replace or actual == digest(content) or actual == old.get(target),
                    f"Existing or locally modified file: {target}; use --replace-existing only after review")


def run_chezmoi(home, targets, action, executable):
    require(targets, "No selected deployment targets")
    with tempfile.TemporaryDirectory(prefix="configs-chezmoi-") as temp:
        work = Path(temp)
        source = work / "source"
        source.mkdir()
        stage(source, targets)
        # Validate rendered shell and TOML files before touching destination.
        for target, (_, content) in targets.items():
            if target.endswith(".json"):
                json.loads(content)
            if target.endswith(".sh"):
                from targets import source_name
                subprocess.run(["bash", "-n", str(source / source_name(target))], check=True, timeout=15)
            if target.endswith(".toml"):
                tomllib.loads(content.decode("utf-8"))
            if target == ".zshrc" or target.endswith(".zsh"):
                zsh = shutil.which("zsh")
                require(zsh, "Zsh required to validate shell config")
                from targets import source_name
                subprocess.run([zsh, "-n", str(source / source_name(target))],
                               check=True, stdin=subprocess.DEVNULL, timeout=15)
        if ".config/foot/foot.ini" in targets:
            foot = shutil.which("foot")
            require(foot, "Foot required for terminal configuration verification")
            from targets import source_name
            subprocess.run([foot, "--check-config", "--config", str(source / source_name(".config/foot/foot.ini"))],
                           check=True, stdin=subprocess.DEVNULL, timeout=15)
        if ".config/hypr/hyprland.lua" in targets:
            hyprland = shutil.which("Hyprland")
            require(hyprland, "Hyprland required for compositor config verification")
            from targets import source_name
            # Isolate verification from an already-running session's IPC sockets.
            runtime = work / "runtime"
            runtime.mkdir(mode=0o700)
            verify_env = dict(os.environ, XDG_RUNTIME_DIR=str(runtime))
            for variable in ("HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "DISPLAY"):
                verify_env.pop(variable, None)
            subprocess.run([hyprland, "--config", str(source / source_name(".config/hypr/hyprland.lua")),
                            "--verify-config"], check=True, env=verify_env, stdin=subprocess.DEVNULL, timeout=30)
        config = work / "chezmoi.json"
        config.write_text("{}\n")
        # Dedicated ephemeral database: no scripts, externals, or run-once state.
        command = [executable, "--config", str(config), "--source", str(source),
                   "--destination", str(home), "--persistent-state", str(work / "state.db")]
        env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(work / "xdg-config"),
                   XDG_DATA_HOME=str(work / "xdg-data"), XDG_STATE_HOME=str(work / "xdg-state"),
                   XDG_CACHE_HOME=str(work / "xdg-cache"))
        # A disposable source and explicit config isolate the user's ordinary chezmoi.
        def call(*args, capture=False):
            return subprocess.run([*command, *args], check=True, env=env,
                                  stdin=subprocess.DEVNULL, timeout=120,
                                  capture_output=capture, text=capture)
        managed = call("managed", "--include=files", "--path-style=relative", capture=True)
        require(set(managed.stdout.splitlines()) == set(targets),
                f"Chezmoi target inventory differs from manifest: {managed.stdout!r}")
        if action == "apply":
            # Only create missing parent directories, never change existing directory modes.
            for target in targets:
                safe_target(home, target).parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            call("apply", "--force", "--include=files")
            call("verify", "--include=files")
        else:
            call(action, "--include=files")
        if action in ("apply", "verify"):
            for target, (_, content) in targets.items():
                require(safe_target(home, target).read_bytes() == content,
                        f"Deployed bytes differ: {target}")


def execute(home, profile, action, replace=False, root=ROOT, runner=run_chezmoi, *, theme=None, palette=None, wallpaper=None, live=False, source_edit=None, provision_sddm=False):
    require(source_edit is None or (action == "apply" and not live), "Source edits require a non-live apply")
    executable = shutil.which("chezmoi")
    require(action == "recover" or executable is not None or runner is not run_chezmoi,
            "Chezmoi is required; no deployment performed")
    directory = state_path(home, create=action == "apply")
    pending = directory / "pending.json"
    saved_file = directory / "state.json"
    if action == "recover":
        require(directory.is_dir(), "No deployment state to recover")
        with lock(directory):
            before = read_json(pending)
            require(before is not None, "No interrupted deployment to recover")
            rollback(home, directory, before)
        return
    def work():
        require(not state_file(pending).exists(), "Interrupted deployment; run --recover first")
        saved = read_json(saved_file)
        selected = profile or (saved or {}).get("profile")
        require(selected, "Select --profile vm, laptop or desktop")
        plan = resolve(root, selected)
        theme_id = theme or (saved or {}).get("theme", "f40")
        palette_mode = palette or (saved or {}).get("palette", "fixed")
        wallpaper_id = (saved or {}).get("wallpaper") if wallpaper is None else (None if wallpaper == "default" else wallpaper)
        targets, deferred = collect(root, plan, theme_id, palette_mode, wallpaper_id)
        for target in sorted(targets):
            safe_target(home, target)
        print(f"Profile: {selected}; theme: {theme_id}/{palette_mode}; selected targets: {len(targets)}; not yet deployed: {', '.join(deferred)}",
              file=sys.stderr)
        if action != "apply":
            runner(home, targets, action, executable)
            return
        preflight(home, targets, saved, replace)
        before = snapshot(home, targets, saved)
        atomic_json(pending, before)
        try:
            runner(home, targets, "apply", executable)
            hashes = dict((saved or {}).get("hashes", {}))
            hashes.update({target: digest(content) for target, (_, content) in targets.items()})
            atomic_json(saved_file, {"profile": selected, "theme": theme_id, "palette": palette_mode, "wallpaper": wallpaper_id, "hashes": hashes})
            # Retain pre-apply bytes after successful changes; unchanged repeats need no backup.
            changed = any(original is None or base64.b64decode(original["data"]) != targets[target][1]
                          for target, original in before["files"].items())
            if changed:
                pending.rename(directory / ("backup-" + uuid.uuid4().hex + ".json"))
            else:
                pending.unlink()
        except BaseException:
            rollback(home, directory, before)
            raise
        return plan
    if action == "apply":
        with lock(directory):
            restore_preview_files(home)
            with source_edit if source_edit is not None else nullcontext():
                plan = work()
            # Outside both rollback scopes, still serialised by the deployment
            # lock. Only real-home successful commits can publish system data.
            if runner is run_chezmoi and home == Path.home() and "sddm" in plan["packages"]["native"]:
                sync_login_theme(root, home, directory, provision=provision_sddm)
                sync_boot_theme(root, home, directory, provision=provision_sddm)
            # A failed runtime refresh does not roll back committed files.
            if live and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") and os.environ.get("WAYLAND_DISPLAY"):
                refresh_live(home, root)
    else:
        require(not preview_journal(home).exists(), "Live appearance preview is active; apply or discard settings before verification")
        work()


def sync_login_theme(root, home, directory, *, provision=False):
    from sddm_theme import sync_committed
    log = directory / "sddm-sync-error.txt"
    try:
        sync_committed(root, home, provision=provision)
        state_file(log).unlink(missing_ok=True)
    except (ValueError, OSError, TypeError, KeyError, configparser.Error, subprocess.SubprocessError) as exc:
        # Home changes were already committed. Report a retryable system sync
        # failure without falsely signalling an appearance rollback to the UI.
        message = f"Desktop committed; SDDM not synchronised: {exc}"
        print(message, file=sys.stderr)
        try:
            atomic_bytes(state_file(log), (message + "\n").encode())
        except (ValueError, OSError) as log_error:
            print(f"Could not record SDDM sync failure: {log_error}", file=sys.stderr)
        if os.environ.get("WAYLAND_DISPLAY") and shutil.which("notify-send"):
            try:
                subprocess.run(["notify-send", "-a", "Settings", "Login theme not synchronised", message],
                               check=False, timeout=5, stdout=subprocess.DEVNULL)
            except (OSError, subprocess.SubprocessError):
                pass


def sync_boot_theme(root, home, directory, *, provision=False):
    from limine import sync_committed
    log = directory / "limine-sync-error.txt"
    try:
        sync_committed(root, home, provision_updates=provision)
        state_file(log).unlink(missing_ok=True)
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        message = f"Desktop committed; Limine not synchronised: {exc}"
        print(message, file=sys.stderr)
        try:
            atomic_bytes(state_file(log), (message + "\n").encode())
        except (ValueError, OSError) as log_error:
            print(f"Could not record Limine sync failure: {log_error}", file=sys.stderr)


def runtime_payload(home):
    """Read only the generated data contract, never evaluate QML."""
    import re
    path = safe_target(home, ".config/quickshell/personal/core/Settings.qml")
    if not path.exists():
        return None
    text = path.read_text()
    result = {}
    for name in ("revision","codeRevision","nativeRevision"):
        match = re.search(r'^\s*readonly property string '+name+r': "([a-f0-9]{64})"$', text, re.M)
        if not match:
            return None
        result[name] = match.group(1)
    for name in ("baseAppearance","themeCatalog","shortcuts","applications","roles","launchArgv","desktop"):
        match = re.search(r'^\s*(?:readonly )?property var '+name+r': \((.*)\)$',text,re.M)
        require(match is not None, f"Missing runtime data: {name}")
        result["appearance" if name=="baseAppearance" else name] = json.loads(match.group(1))
    return result


def hot_refresh(home, root=ROOT):
    """Update a compatible running shell without destroying its windows."""
    payload = runtime_payload(home)
    if payload is None:
        return False
    command = ["qs", "ipc", "-p", str(home/".config/quickshell/personal"), "call", "desktop"]
    try:
        status = subprocess.run([*command,"status"],capture_output=True,text=True,check=True,timeout=4)
        running = json.loads(status.stdout)
    except (OSError, ValueError, subprocess.SubprocessError):
        return False
    if running.get("codeRevision") != payload["codeRevision"]:
        return False
    # Only reload native compositor config if functional/native sources changed.
    if running.get("nativeRevision") != payload["nativeRevision"]:
        subprocess.run(["hyprctl","reload"],check=True,timeout=15)
        errors = subprocess.run(["hyprctl","configerrors"],capture_output=True,text=True,check=True,timeout=15)
        require(not errors.stdout.strip(), f"Hyprland reports config errors: {errors.stdout}")
    previous = subprocess.run([*command,"currentNativeAppearance"],capture_output=True,text=True,check=True,timeout=5)
    prior = json.loads(previous.stdout)
    from appearance.live_preview import apply
    warning = apply(root,home,payload["appearance"],prior,runner=subprocess.run,force_foot=True)
    payload["nativeOK"] = not bool(warning)
    # No fallback restart on a supported shell: failures remain explicit instead.
    response = subprocess.run([*command,"commitRuntime",json.dumps(payload,separators=(",",":"))],
                              capture_output=True,text=True,check=True,timeout=10)
    require(response.stdout.strip()=="true", "Running shell rejected the runtime settings update")
    if warning:
        print("Live appearance warning: "+warning,file=sys.stderr)
        if shutil.which("notify-send"):
            subprocess.run(["notify-send","-a","Settings","Live appearance limited",warning],check=False)
    return True


def refresh_live(home, root=ROOT):
    try:
        if hot_refresh(home, root):
            return True
        subprocess.run(["hyprctl", "reload"], check=True, timeout=15)
        result = subprocess.run(["hyprctl", "configerrors"], check=True, capture_output=True, text=True, timeout=15)
        require(not result.stdout.strip(), f"Hyprland reports config errors: {result.stdout}")
        # Reloading the configuration alone does not reload the cursor manager.
        # Apply the committed cursor after a code/native refresh as well.
        payload = runtime_payload(home)
        if payload is not None:
            from appearance.live_preview import cursor_commands, foot_command
            for command in cursor_commands(home, payload["appearance"]):
                cursor = subprocess.run(command, capture_output=True, text=True, check=True, timeout=10)
                if command[0] == "hyprctl":
                    require(cursor.stdout.strip().lower() in ("", "ok"), f"Cursor refresh failed: {cursor.stdout}")
            subprocess.run(foot_command(root, payload["appearance"]), check=True, timeout=10)
        subprocess.run(["bash", str(home / ".config/personal-desktop/appearance/wallpaper.sh")],
                       check=True, stdin=subprocess.DEVNULL, timeout=100)
        subprocess.run(["bash", str(home / ".config/quickshell/personal/session.sh"), "start"],
                       check=True, stdin=subprocess.DEVNULL, timeout=150)
        return False
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        raise ValueError(f"Files committed; live refresh failed (retry sync or restart session): {exc}") from exc


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    destination = parser.add_mutually_exclusive_group(required=True)
    destination.add_argument("--test-home", help="Existing private disposable directory, not your home")
    destination.add_argument("--home", action="store_true", help="Explicit deployment to the actual account home")
    parser.add_argument("--profile")
    parser.add_argument("--theme", help="Theme profile ID; defaults to saved choice")
    parser.add_argument("--palette", choices=("fixed","wallpaper"))
    parser.add_argument("--wallpaper", help="Wallpaper ID, or default to use theme's wallpaper")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--dry-run", action="store_true")
    modes.add_argument("--apply", action="store_true")
    modes.add_argument("--verify", action="store_true")
    modes.add_argument("--recover", action="store_true")
    parser.add_argument("--replace-existing", action="store_true",
                        help="Allow overwriting differing existing files after explicit review; backups retained")
    parser.add_argument("--no-live-refresh", action="store_true", help="Persist configuration without restarting live components")
    args = parser.parse_args()
    try:
        require(not args.replace_existing or args.apply, "--replace-existing requires --apply")
        require(not args.recover or not any((args.profile,args.theme,args.palette,args.wallpaper)), "--recover does not select appearance or profile")
        action = "apply" if args.apply else "verify" if args.verify else "recover" if args.recover else "diff"
        if args.home:
            home = safe_live_home(args.profile)
            from install import detect_profile, is_vm
            profile = args.profile or (read_json(state_path(home) / "state.json", {}) or {}).get("profile") or detect_profile(is_vm())
            execute(home, profile if action != "recover" else None, action, args.replace_existing, theme=args.theme, palette=args.palette, wallpaper=args.wallpaper, live=not args.no_live_refresh, provision_sddm=args.apply and sys.stdin.isatty())
        else:
            execute(safe_home(args.test_home), args.profile, action, args.replace_existing, theme=args.theme, palette=args.palette, wallpaper=args.wallpaper)
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print(f"Deployment failed: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
