"""Resolve historical Stage 7 candidate selections without modifying the system."""
import argparse
import json
from pathlib import Path
import re
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[2]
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


def package_set(value, label):
    value = table(value, {"native", "aur"}, label)
    native, aur = (set(names(value[k], label+"."+k)) for k in ("native", "aur"))
    require(not native & aur, f"{label}: package source conflict")
    return native, aur


def load_modules(root):
    modules = {}
    for source in ("apps", "linux/components"):
        for path in sorted((root / source).glob("*/module.toml")):
            key = name(path.parent.name, "module")
            require(key not in modules, f"Duplicate module: {key}")
            app = table(read(path), {"application"}, key)["application"]
            app = table(app, {"command", "terminal", "roles", "terminal_prefix"},
                        key, {"command", "terminal", "roles"})
            name(app["command"], key + " command")
            require(type(app["terminal"]) is bool, key + ": terminal must be boolean")
            capabilities = set(names(app["roles"], key + " roles"))
            require(capabilities <= ROLES, key + ": unknown role capability")
            require(("shell" in capabilities) == (source == "linux/components"),
                    key + ": shell belongs to linux/components")
            if "terminal" in capabilities:
                require(not app["terminal"], key + ": terminal cannot require a terminal")
                require("terminal_prefix" in app, key + ": missing launch prefix")
                require(isinstance(app["terminal_prefix"], list) and all(
                    isinstance(v, str) and re.fullmatch(r"-?[a-zA-Z0-9][a-zA-Z0-9_.+-]*", v)
                    for v in app["terminal_prefix"]), key + ": invalid launch prefix")
            else:
                require("terminal_prefix" not in app, key + ": unexpected launch prefix")
            modules[key] = app
    return modules


def resolve(root, profile):
    name(profile, "profile")
    folder = root / "hardware" / profile
    require((folder / "profile.toml").is_file(), f"Unknown profile: {profile}")
    defaults = table(read(root / "linux/selections.toml"),
                     {"roles", "selection", "system"}, "selections")
    roles = dict(table(defaults["roles"], ROLES, "default roles"))
    selection = table(defaults["selection"], {"additional"}, "default selection")
    additional = set(names(selection["additional"], "additional"))
    system = table(defaults["system"], {"kernels", "compositor"}, "system")
    kernels = names(system["kernels"], "kernels")
    require(system["compositor"] == "hyprland", "Only historical Hyprland candidate is mapped")
    override = table(read(folder / "profile.toml"), {"roles", "selection"}, "profile")
    roles.update(table(override["roles"], ROLES, "profile roles", set()))
    changes = table(override["selection"], {"add", "exclude"}, "profile selection")
    add, exclude = (set(names(changes[k], k)) for k in ("add", "exclude"))
    require(not add & exclude, "Profile adds and excludes the same application")
    modules = load_modules(root)
    references = additional | add | exclude | {name(v, k) for k, v in roles.items()}
    require(references <= modules.keys(), f"Unknown modules: {sorted(references-modules.keys())}")
    for role, module in roles.items():
        require(role in modules[module]["roles"], f"{module}: incompatible with {role} role")
    require(not set(roles.values()) & exclude, "Cannot exclude an active role; override its role first")
    selected = sorted((additional - exclude) | add | set(roles.values()))
    catalog = table(read(root / "linux/packages.toml"), {"arch"}, "package manifest")["arch"]
    catalog = table(catalog, {"base", "modules", "profiles", "kernels", "trials"}, "arch",
                    {"base", "modules", "profiles", "kernels"})
    # Explicit isolated trials are validated but never alter normal package selections.
    require(isinstance(catalog.get("trials", {}), dict), "Invalid trial package mappings")
    for key, value in catalog.get("trials", {}).items():
        package_set(value, "trials." + name(key, "trial"))
    require(set(catalog["modules"]) == set(modules), "Module package mapping mismatch")
    profiles = {p.parent.name for p in (root / "hardware").glob("*/profile.toml")}
    require(set(catalog["profiles"]) == profiles, "Profile package mapping mismatch")
    require(set(kernels) <= set(catalog["kernels"]), "Unknown kernel mapping")
    # Validate inactive mappings too, so changes cannot leave invalid latent configuration.
    mappings = {group: {name(k, group): package_set(v, group+"."+k)
                         for k, v in catalog[group].items()}
                for group in ("modules", "profiles", "kernels")}
    native, aur = package_set(catalog["base"], "base")
    for group, keys in (("profiles", [profile]), ("modules", selected), ("kernels", kernels)):
        for key in keys:
            n, a = mappings[group][key]
            native.update(n)
            aur.update(a)
    require(not native & aur, f"Conflicting package sources: {sorted(native & aur)}")
    monitor = folder / "monitors.lua"
    if not monitor.is_file() or not monitor.read_text().strip():
        monitor = root / "linux/hyprland/monitors.lua"
    require(monitor.is_file() and monitor.read_text().strip(), "Missing or empty shared monitor fallback")
    terminal = modules[roles["terminal"]]
    launches = {}
    for role, key in roles.items():
        app = modules[key]
        launches[role] = ([terminal["command"], *terminal["terminal_prefix"], app["command"]]
                          if app["terminal"] else [app["command"]])
    # Shell is an executable, not a desktop launch action.
    launches["shell"] = [modules[roles["shell"]]["command"]]
    return {"profile": profile, "roles": roles, "selected": selected,
            "applications": {k: modules[k] for k in selected}, "launch_argv": launches,
            "packages": {"native": sorted(native), "aur": sorted(aur)},
            "monitors": monitor.relative_to(root).as_posix(),
            "system": system, "install_ready": False,
            "blockers": ["Candidate selections not approved", "Installer and runtime verification pending",
                         *([] if kernels else ["No kernel policy selected"])]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--profile")
    group.add_argument("--all", action="store_true")
    args = parser.parse_args()
    try:
        if args.all:
            profiles = sorted(p.parent.name for p in (ROOT / "hardware").glob("*/profile.toml"))
            require(profiles, "No device profiles")
            result = {p: resolve(ROOT, p) for p in profiles}
        else:
            result = resolve(ROOT, args.profile)
        print(json.dumps(result, indent=2, sort_keys=True))
    except (ValueError, OSError, TypeError, AttributeError) as exc:
        print(f"Configuration error: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
