"""Chezmoi deployment with explicit Stage 4 real-home VM opt-in."""
import argparse
import base64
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



def safe_live_home():
    """Stage 4 live test is intentionally limited to the actual unprivileged VM home."""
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
    result = subprocess.run(["systemd-detect-virt", "--vm"], capture_output=True, text=True)
    require(result.returncode == 0, "Stage 4 real-home apply is limited to the verified VM")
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


def execute(home, profile, action, replace=False, root=ROOT, runner=run_chezmoi, *, theme=None, palette=None, wallpaper=None, live=False, source_edit=None):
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
        # Live refresh is deliberately after the committed file transaction.
        # A failed reload reports an error without claiming file rollback.
        if live and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") and os.environ.get("WAYLAND_DISPLAY"):
            refresh_live(home)
    if action == "apply":
        with lock(directory):
            with source_edit if source_edit is not None else nullcontext():
                work()
    else:
        work()


def refresh_live(home):
    try:
        subprocess.run(["hyprctl", "reload"], check=True, timeout=15)
        result = subprocess.run(["hyprctl", "configerrors"], check=True, capture_output=True, text=True, timeout=15)
        require(not result.stdout.strip(), f"Hyprland reports config errors: {result.stdout}")
        subprocess.run(["bash", str(home / ".config/personal-desktop/appearance/wallpaper.sh")],
                       check=True, stdin=subprocess.DEVNULL, timeout=100)
        subprocess.run(["bash", str(home / ".config/quickshell/personal/session.sh"), "start"],
                       check=True, stdin=subprocess.DEVNULL, timeout=150)
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        raise ValueError(f"Files committed; live refresh failed (retry sync or restart session): {exc}") from exc


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    destination = parser.add_mutually_exclusive_group(required=True)
    destination.add_argument("--test-home", help="Existing private disposable directory, not your home")
    destination.add_argument("--home", action="store_true", help="Explicit real-home deployment on the verified VM only")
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
            require(args.profile in (None, "vm"), "Real-home stage supports VM profile only")
            execute(safe_live_home(), "vm" if action != "recover" else None, action, args.replace_existing, theme=args.theme, palette=args.palette, wallpaper=args.wallpaper, live=not args.no_live_refresh)
        else:
            execute(safe_home(args.test_home), args.profile, action, args.replace_existing, theme=args.theme, palette=args.palette, wallpaper=args.wallpaper)
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print(f"Deployment failed: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
