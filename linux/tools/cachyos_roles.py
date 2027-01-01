#!/usr/bin/env python3
"""Reuse the central application resolver, without its legacy OS provisioning."""
import argparse
import json
from pathlib import Path
import shlex
from resolve import ROOT, load_modules, read, require, ROLES

GAMING = {"steam", "lutris", "gamemode"}

def plan(root=ROOT, profile=None):
    config = read(root / "linux/selections.toml")
    roles = dict(config["roles"])
    selected = set(config["selection"]["additional"]) - GAMING
    if profile:
        override = read(root / "hardware" / profile / "profile.toml")
        roles.update(override["roles"])
        selected.update(override["selection"]["add"])
        selected.difference_update(override["selection"]["exclude"])
    modules = load_modules(root)
    require(set(roles) == ROLES, "Invalid roles")
    for role, module in roles.items():
        require(module in modules and role in modules[module]["roles"], f"Invalid {role}: {module}")
    terminal = modules[roles["terminal"]]
    prefix = [terminal["command"], *terminal["terminal_prefix"]]
    argv = {role: (prefix if modules[key]["terminal"] else []) + [modules[key]["command"]]
            for role, key in roles.items()}
    selected |= set(roles.values())
    selected -= GAMING
    packages = read(root / "linux/packages.toml")["arch"]["modules"]
    return argv, {kind: sorted({p for k in selected for p in packages[k][kind]}) for kind in ("native", "aur")}

def render(directory, argv):
    files = {
        ".config/quickshell/roles.json": json.dumps(argv, indent=2) + "\n",
        ".config/hypr/modules/programs.lua": "return {\n" + "".join(
            f"    {role} = {json.dumps(shlex.join(args))},\n" for role,args in sorted(argv.items())) + "}\n",
        ".config/zsh/roles.zsh": "\n".join(
            f"export desktop_{role}={shlex.quote(args[-1])}" for role,args in sorted(argv.items())) + "\n"
    }
    for name, contents in files.items():
        path = directory / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(contents)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["native", "aur", "render"])
    parser.add_argument("--directory", type=Path)
    parser.add_argument("--profile", choices=["desktop", "laptop", "vm"])
    args = parser.parse_args()
    argv, packages = plan(profile=args.profile)
    if args.action == "render":
        render(args.directory, argv)
    else:
        print("\n".join(packages[args.action]))
