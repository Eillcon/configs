#!/usr/bin/env python3
"""Small, explicit installer and role launcher; no persistent daemon."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib

ROOT = Path(__file__).resolve().parents[1]
HOME = Path.home().resolve()
CFG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "personal-desktop"
BIN = HOME / ".local/bin"
LEDGER = STATE / "managed.json"
NAME = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9_-]*\Z")
def die(message):
    raise RuntimeError(message)
def load(path):
    with path.open("rb") as file:
        return tomllib.load(file)
def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)
def selected(root=ROOT):
    data = load(root / "defaults.toml")
    roles = data["roles"]
    if any(not isinstance(v, str) for v in roles.values()):
        die("Roles must contain module names or empty strings")
    names = list(dict.fromkeys([v for v in roles.values() if v] + data["selection"]["additional"]))
    modules = {}
    for name in names:
        if not isinstance(name, str) or not NAME.fullmatch(name):
            die(f"Invalid module: {name}")
        module = load(root / "apps" / name / "module.toml")
        if not module["application"]["command"]:
            die(f"Module {name} has no installation/launch mapping")
        modules[name] = module
    return roles, modules
def packages(root=ROOT):
    _, modules = selected(root)
    native = list(load(root / "linux/system.toml")["packages"]["arch"]["required"])
    aur = []
    for mod in modules.values():
        p = mod["packages"]["arch"]
        native.extend(p["native"])
        aur.extend(p["aur"])
    if aur:
        native.extend(["base-devel", "git"])
    # Selected plugin build/runtime requirements are independent of app roles.
    for source in load(root / "linux/plugins/selected.toml")["source"].values():
        native.extend(source.get("packages", []))
    return sorted(set(native)), sorted(set(aur))
def distro():
    text = Path("/etc/os-release").read_text()
    vals = dict(line.split("=", 1) for line in text.splitlines() if "=" in line and not line.startswith("#"))
    return vals.get("ID", "").strip('"'), vals.get("ID_LIKE", "").strip('"').split()
def arch_only():
    ident, like = distro()
    if ident not in ("arch", "cachyos") and "arch" not in like:
        die(f"Unsupported distro {ident}; no packages changed. Add and test a native mapping first.")
    if not shutil.which("pacman"):
        die("pacman unavailable")
def digest(data):
    return hashlib.sha256(data).hexdigest()
def checked(path):
    if not path.is_absolute() or not path.is_relative_to(HOME) or ".." in path.parts:
        die(f"Path outside home: {path}")
    for p in [path, *path.parents]:
        if p == HOME:
            break
        if p.is_symlink():
            die(f"Refusing linked target/parent: {p}")
        if p.exists() and (not p.is_file() if p == path else not p.is_dir()):
            die(f"Unexpected path type: {p}")
def atomic(path, data, mode=0o600):
    checked(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        tmp = Path(f.name)
        f.write(data)
    try:
        tmp.chmod(mode)
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)
def render(source):
    return source.read_text().replace("@CONFIG@", str(CFG)).replace("@BIN@", str(BIN)).encode()
def desired():
    roles, mods = selected()
    result = {}
    def add(source, dest, transform=False):
        p = ROOT / source
        result[dest] = render(p) if transform else p.read_bytes()
    add("linux/compositors/mango/config.conf", CFG / "mango/config.conf", True)
    add("linux/desktop/noctalia/config.toml", CFG / "noctalia/config.toml", True)
    # Template selection follows active app roles.
    path = CFG / "noctalia/config.toml"
    text = result[path].decode()
    if "foot" not in mods:
        text = text.replace('builtin_ids = ["mango", "foot"]', 'builtin_ids = ["mango"]')
    sources = load(ROOT / "linux/plugins/selected.toml")["source"]
    ids = [name for source in sources.values() for name in source["ids"]]
    text = text.replace("enabled = []\nauto_update", "enabled = " + json.dumps(ids) + "\nauto_update")
    for key, source in sources.items():
        location = "~/.local/share/personal-desktop/plugins/" + key + "-" + source["revision"][:12]
        text += "\n[[plugins.source]]\nname = " + json.dumps("pinned-" + key) + "\nkind = \"path\"\nlocation = " + json.dumps(location) + "\nenabled = true\n"
    result[path] = text.encode()
    for p in sorted((ROOT / "linux/wallpapers").glob("*.webp")):
        add(p.relative_to(ROOT), CFG / "noctalia/wallpapers" / p.name)
    # Each selected app owns its own deployment mapping. No central app-specific cases.
    for name, module in mods.items():
        for entry in module.get("deploy", []):
            source = Path(entry["source"])
            target = Path(entry["target"])
            if source.is_absolute() or target.is_absolute() or ".." in source.parts or ".." in target.parts:
                die(f"Unsafe deployment mapping in {name}")
            location = CFG if entry["base"] == "config" else HOME if entry["base"] == "home" else None
            if location is None:
                die(f"Unknown deployment base in {name}")
            dest = location / target
            if dest in result:
                die(f"Duplicate deployment destination: {dest}")
            add(Path("apps") / name / source, dest)
    # Preserve an already-generated include across subsequent deployments.
    for target, generated, directive in [
        (CFG / "mango/config.conf", CFG / "mango/noctalia.conf", "source"),
        (CFG / "foot/foot.ini", CFG / "foot/noctalia.ini", "include"),
    ]:
        if target in result and generated.is_file() and not generated.is_symlink():
            line = directive + "=" + str(generated)
            if line.encode() not in result[target]:
                result[target] += ("\n" + line + "\n").encode()
    # Wrapper resolves checkout dynamically through its explicit installed path.
    import shlex
    result[BIN / "desktopctl"] = ("#!/bin/sh\nexec python3 " + shlex.quote(str(ROOT / "tools/desktopctl.py")) + ' "$@"\n').encode()
    return result
def preflight(files):
    checked(LEDGER)
    ledger = json.loads(LEDGER.read_text()) if LEDGER.exists() else {}
    for target, data in files.items():
        checked(target)
        if target.exists():
            current = target.read_bytes()
            if current != data and ledger.get(str(target)) != digest(current):
                # Native template may append exactly one known include. Allow no other changes.
                variants = []
                if target == CFG / "mango/config.conf":
                    variants = [f"source={CFG}/mango/noctalia.conf", "source=~/.config/mango/noctalia.conf"]
                elif target == CFG / "foot/foot.ini":
                    variants = [f"include={CFG}/foot/noctalia.ini", "include=~/.config/foot/noctalia.ini"]
                cleaned = current
                for line in variants:
                    for separator in ("\n", "\n\n"):
                        suffix = (separator + line + "\n").encode()
                        if cleaned.endswith(suffix):
                            candidate = cleaned[:-len(suffix)] + b"\n"
                            if ledger.get(str(target)) == digest(candidate):
                                cleaned = candidate
                                break
                    if ledger.get(str(target)) == digest(cleaned):
                        break
                if ledger.get(str(target)) == digest(cleaned):
                    continue
                die(f"Local or unmanaged config differs: {target}. Back up and review before install.")
    # Noctalia GUI settings override hand-written files. Never delete or overwrite them.
    overrides = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "noctalia/settings.toml"
    if overrides.exists():
        print(f"NOTICE: GUI overrides exist at {overrides}; review them before expecting identical appearance.", file=sys.stderr)
    return ledger
def deploy(files):
    ledger = preflight(files)
    # Back up every changed existing file before the first write. This is user-local.
    changed = [(target, data) for target, data in files.items()
               if not target.exists() or target.read_bytes() != data]
    if changed:
        STATE.mkdir(parents=True, exist_ok=True)
        backup = Path(tempfile.mkdtemp(prefix="backup-", dir=STATE))
        for target, _ in changed:
            if target.exists():
                dest = backup / target.relative_to(HOME)
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(target, dest)
        print(f"Existing changed files backed up to {backup}")
    for target, data in files.items():
        if not target.exists() or target.read_bytes() != data:
            atomic(target, data, 0o755 if target == BIN / "desktopctl" else 0o600)
        ledger[str(target)] = digest(data)
    atomic(LEDGER, json.dumps(ledger, indent=2).encode())
def aur_install(name):
    if subprocess.run(["pacman", "-Q", name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
        return
    if not NAME.fullmatch(name):
        die("Invalid AUR name")
    with tempfile.TemporaryDirectory(prefix="configs-aur-") as tmp:
        repo = Path(tmp) / name
        run("git", "clone", "--depth", "1", f"https://aur.archlinux.org/{name}.git", str(repo))
        run("git", "ls-files", cwd=repo)
        print((repo / "PKGBUILD").read_text())
        if input(f"Review all sources in {repo}. Type install to build {name}: ") != "install":
            die("AUR build cancelled")
        run("makepkg", "-si", cwd=repo)
def ensure_plugins(fetch=False):
    """Materialise only the selected, revision-pinned upstream plugin directories."""
    sources = load(ROOT / "linux/plugins/selected.toml")["source"]
    data_home = HOME / ".local/share/personal-desktop/plugins"
    for key, source in sources.items():
        if not NAME.fullmatch(key) or not re.fullmatch(r"[0-9a-f]{40}", source["revision"]):
            die("Invalid plugin source pin")
        dest = data_home / (key + "-" + source["revision"][:12])
        marker = dest / ".revision"
        checked(marker)
        expected = source["revision"] + "\n" + "\n".join(source["directories"])
        # Existing source is never silently replaced.
        if marker.exists():
            if marker.read_text() != expected:
                die(f"Plugin source marker differs: {dest}")
            for directory in source["directories"]:
                if not NAME.fullmatch(directory):
                    die("Invalid plugin directory")
                checked(dest / directory / "plugin.toml")
                if not (dest / directory / "plugin.toml").is_file():
                    die(f"Plugin source incomplete: {dest}")
            continue
        if not fetch:
            die("Pinned plugins not installed; run ./install.sh --apply")
        if dest.exists():
            die(f"Unmanaged plugin destination: {dest}")
        dest.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix=".plugin-stage-", dir=dest.parent) as tmp:
            stage = Path(tmp)
            checkout = stage / "checkout"
            checkout.mkdir()
            run("git", "init", "-q", str(checkout))
            run("git", "-C", str(checkout), "fetch", "--depth=1", source["url"], source["revision"])
            run("git", "-C", str(checkout), "checkout", "--detach", "FETCH_HEAD")
            actual = subprocess.check_output(["git", "-C", str(checkout), "rev-parse", "HEAD"], text=True).strip()
            if actual != source["revision"]:
                die("Plugin revision mismatch")
            output = stage / "selected"
            output.mkdir()
            for directory in source["directories"]:
                if not NAME.fullmatch(directory):
                    die("Invalid plugin directory")
                src = checkout / directory
                if not (src / "plugin.toml").is_file() or src.is_symlink() or any(x.is_symlink() for x in src.rglob("*")):
                    die(f"Invalid plugin directory: {src}")
                shutil.copytree(src, output / directory)
            (output / ".revision").write_text(expected)
            os.rename(output, dest)

def install(apply=False, config_only=False):
    arch_only()
    if os.geteuid() == 0:
        die("Run as the regular desktop user")
    if CFG != HOME / ".config" or any(c.isspace() or c in "\\\"" for c in str(HOME)):
        die("Initial Mango integration requires default XDG_CONFIG_HOME and a simple home path")
    native, aur = packages()
    files = desired()
    preflight(files)
    print("Native packages:", " ".join(native))
    print("Reviewed AUR packages:", " ".join(aur) or "(none)")
    print("Managed destinations:", *files, sep="\n  ")
    if not apply and not config_only:
        print("Plan only. Run ./install.sh --apply on a clean VM.")
        return
    if not config_only:
        # Full upgrade, never partial. Steam requires multilib in pacman.conf.
        if "steam" in native:
            repos = subprocess.check_output(["pacman-conf", "--repo-list"], text=True).split()
            if "multilib" not in repos:
                die("Steam selected but multilib is disabled. Enable it deliberately or remove steam from defaults.toml.")
        run("sudo", "pacman", "-Syu", "--needed", *native)
        for name in aur:
            aur_install(name)
    if not shutil.which("noctalia"):
        die("Noctalia v5 required before deployment")
    ensure_plugins(fetch=not config_only)
    # Validate the candidate as an isolated file before touching user config.
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "config.toml"
        path.write_bytes(files[CFG / "noctalia/config.toml"])
        run("noctalia", "config", "validate", str(path))
        mango_path = Path(tmp) / "mango.conf"
        mango_path.write_bytes(files[CFG / "mango/config.conf"])
        run("mango", "-c", str(mango_path), "-p")
    deploy(files)
    print("Config deployed. Start Mango from a clean login/TTY; verify lock and native templates.")
    print("No services, display manager, passwords, kernel or existing applications were removed.")
def app(role, args):
    roles, mods = selected()
    name = roles.get(role)
    if not name:
        die(f"No app selected for role {role}")
    mod = mods[name]["application"]
    cmd = [mod["command"], *args]
    if mod.get("terminal"):
        term = mods[roles["terminal"]]["application"]["command"]
        cmd = [term, "-e", *cmd]
    os.execvp(cmd[0], cmd)
def project(name):
    if not NAME.fullmatch(name):
        die("Invalid preset name")
    data = load(ROOT / "linux/workspaces" / (name + ".toml"))
    tag = data["tag"]
    if type(tag) is not int or not 1 <= tag <= 9:
        die("Invalid tag")
    if data["layout"] not in ("tile", "scroller", "grid", "deck", "monocle", "dwindle"):
        die("Unknown layout")
    directory = (HOME / "Projects" / data["directory"]).resolve()
    if not directory.is_relative_to(HOME / "Projects") or not directory.is_dir():
        die(f"Project directory not present: {directory}")
    roles, mods = selected()
    launches = []
    for role in data["roles"]:
        mod = mods[roles[role]]["application"]
        args = [str(directory)] if role == "editor" else data.get("urls", []) if role == "browser" else []
        if role == "browser" and any(not url.startswith(("https://", "http://")) for url in args):
            die("Only explicitly saved HTTP(S) URLs supported")
        cmd = [mod["command"], *args]
        if mod.get("terminal"):
            cmd = [mods[roles["terminal"]]["application"]["command"], "-e", *cmd]
        if not shutil.which(cmd[0]):
            die(f"Missing executable {cmd[0]}")
        launches.append(cmd)
    run("mmsg", "dispatch", f"view,{tag},0")
    run("mmsg", "dispatch", "setlayout," + data["layout"])
    for cmd in launches:
        subprocess.Popen(cmd, cwd=directory, start_new_session=True)
def sync(action):
    if action == "status":
        run("git", "-C", str(ROOT), "status", "--short", "--branch")
        return
    if action == "capture":
        out = ROOT / ".local/noctalia.export.toml"
        out.parent.mkdir(mode=0o700, exist_ok=True)
        if out.exists():
            die(f"Review or move previous export first: {out}")
        data = subprocess.check_output(["noctalia", "config", "export", "--credentials", "omit"])
        fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "wb") as f:
            f.write(data)
        print(f"Private export: {out}. Review secrets and machine fields; merge portable changes into linux/desktop/noctalia/config.toml manually. Never commit raw export.")
        return
    if action == "pull":
        if subprocess.check_output(["git", "-C", str(ROOT), "status", "--porcelain"]):
            die("Commit/review local changes before pull")
        preflight(desired())
        run("git", "-C", str(ROOT), "pull", "--ff-only")
        print("Pulled; run ./install.sh --config-only to review/apply. GUI overrides may mask incoming changes.")
        return
    if action == "push":
        if subprocess.check_output(["git", "-C", str(ROOT), "status", "--porcelain"]):
            die("Review and commit intended files first; no automatic staging.")
        run("git", "-C", str(ROOT), "push")
ACTIONS = {
    "Open settings": ["settings-toggle"],
    "Open control centre": ["panel-toggle", "control-center"],
    "Choose wallpaper": ["panel-toggle", "wallpaper"],
    "Open clipboard": ["panel-toggle", "clipboard"],
    "Lock session": ["session", "lock"],
    "Volume up": ["volume-up"],
    "Volume down": ["volume-down"],
    "Mute audio": ["volume-mute"],
}
def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="command", required=True)
    ins = sub.add_parser("install")
    group = ins.add_mutually_exclusive_group()
    group.add_argument("--apply", action="store_true")
    group.add_argument("--config-only", action="store_true")
    sub.add_parser("check")
    a = sub.add_parser("app")
    a.add_argument("role")
    a.add_argument("args", nargs=argparse.REMAINDER)
    sub.add_parser("projects")
    sub.add_parser("actions")
    act = sub.add_parser("action")
    act.add_argument("name")
    pr = sub.add_parser("project")
    pr.add_argument("name")
    s = sub.add_parser("sync")
    s.add_argument("action", choices=["status", "capture", "pull", "push"], default="status", nargs="?")
    args = p.parse_args()
    if args.command == "install":
        install(args.apply, args.config_only)
    elif args.command == "check":
        selected()
        packages()
        for path in ROOT.rglob("*.toml"):
            if ".local" not in path.parts and "legacy" not in path.parts:
                load(path)
        print("Manifest and TOML parse checks passed")
    elif args.command == "app":
        app(args.role, args.args)
    elif args.command == "project":
        project(args.name)
    elif args.command == "projects":
        for path in sorted((ROOT / "linux/workspaces").glob("*.toml")):
            if path.stem != "example":
                print(path.stem)
    elif args.command == "actions":
        for name in ACTIONS:
            print(name)
    elif args.command == "action":
        if args.name not in ACTIONS:
            die("Unknown action")
        run("noctalia", "msg", *ACTIONS[args.name])
    else:
        sync(args.action)
if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        print(f"desktopctl: {error}", file=sys.stderr)
        sys.exit(1)
