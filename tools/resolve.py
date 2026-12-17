"""Resolve desktop manifests without modifying the machine (Python 3.11+)."""
import argparse
import json
from pathlib import Path
import re
import sys
import tomllib

ROOT = Path(__file__).resolve().parent.parent
ROLES = {"browser", "editor", "terminal", "shell", "file_manager"}
NAME = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9_.+-]*")

def require(condition, message):
    if not condition:
        raise ValueError(message)

def table(value, keys, label, required=None):
    require(isinstance(value, dict), f"{label}: expected table")
    require(set(value) <= keys, f"{label}: unknown keys {set(value)-keys}")
    require((keys if required is None else required) <= set(value),
            f"{label}: missing required keys")
    return value

def name(value, label):
    require(isinstance(value, str) and NAME.fullmatch(value),
            f"{label}: invalid name {value!r}")
    return value

def names(value, label):
    require(isinstance(value, list), f"{label}: expected array")
    result = [name(v, label) for v in value]
    require(len(result) == len(set(result)), f"{label}: duplicate entries")
    return result

def read(path):
    with path.open("rb") as stream:
        return tomllib.load(stream)

def packages(path):
    native, aur = set(), set()
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        target = aur if line.startswith("aur:") else native
        target.add(name(line.removeprefix("aur:"), str(path)))
    return native, aur

def resolve(root, profile):
    name(profile, "profile")
    folder = root / "hardware" / profile
    require((folder / "profile.toml").is_file(), f"Unknown profile: {profile}")
    defaults = table(read(root / "defaults.toml"), {"roles", "selection"}, "defaults")
    roles = dict(table(defaults["roles"], ROLES, "default roles"))
    selection = table(defaults["selection"], {"additional"}, "default selection")
    additional = set(names(selection["additional"], "additional"))
    override = table(read(folder / "profile.toml"), {"roles", "selection"}, "profile")
    roles.update(table(override["roles"], ROLES, "profile roles", set()))
    changes = table(override["selection"], {"add", "exclude"}, "profile selection")
    add, exclude = (set(names(changes[k], k)) for k in ("add", "exclude"))
    require(not add & exclude, "Profile adds and excludes the same application")
    modules = {}
    for path in sorted((root / "apps").glob("*/module.toml")):
        key = name(path.parent.name, "module")
        module = table(read(path), {"application", "packages"}, key)
        app = table(module["application"], {"command", "terminal"}, key)
        name(app["command"], key + " command")
        require(type(app["terminal"]) is bool, key + ": terminal must be boolean")
        arch = table(table(module["packages"], {"arch"}, key)["arch"],
                     {"native", "aur"}, key)
        for kind in ("native", "aur"):
            names(arch[kind], key + " " + kind)
        require(not set(arch["native"]) & set(arch["aur"]), key + ": package source conflict")
        modules[key] = module
    references = additional | add | exclude | {name(v, k) for k, v in roles.items()}
    require(references <= modules.keys(), f"Unknown modules: {sorted(references-modules.keys())}")
    selected = sorted((additional - exclude) | add | set(roles.values()))
    native, aur = packages(root / "linux/packages.txt")
    hn, ha = packages(folder / "packages.txt")
    native |= hn
    aur |= ha
    for key in selected:
        arch = modules[key]["packages"]["arch"]
        native.update(arch["native"])
        aur.update(arch["aur"])
    require(not native & aur, f"Conflicting package sources: {sorted(native & aur)}")
    monitor = folder / "monitors.lua"
    if not monitor.is_file() or not monitor.read_text().strip():
        monitor = root / "linux/hyprland/monitors.lua"
    return {"profile": profile, "roles": roles, "selected": selected,
            "applications": {k: modules[k]["application"] for k in selected},
            "packages": {"native": sorted(native), "aur": sorted(aur)},
            "monitors": monitor.relative_to(root).as_posix()}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--profile")
    group.add_argument("--all", action="store_true")
    args = parser.parse_args()
    try:
        if args.all:
            profiles = sorted(p.name for p in (ROOT / "hardware").iterdir() if p.is_dir())
            require(profiles, "No device profiles")
            result = {p: resolve(ROOT, p) for p in profiles}
        else:
            result = resolve(ROOT, args.profile)
        print(json.dumps(result, indent=2, sort_keys=True))
    except (ValueError, OSError) as exc:
        print(f"Configuration error: {exc}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
