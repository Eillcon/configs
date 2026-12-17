#!/usr/bin/env python3

import hashlib
import json
import os
import re
import sys
import tempfile
from pathlib import Path

from monitors import read, rule_chunk

STATE = Path(os.environ.get(
    "XDG_STATE_HOME", Path.home() / ".local/state"
)) / "quickshell"

SETTINGS = STATE / "settings.json"
IDENTITIES = STATE / "display-identities.json"


def load(path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return {}


def hardware():
    found = {}

    for path in Path("/sys/class/drm").glob("card*-*"):
        try:
            if (path / "status").read_text().strip() != "connected":
                continue

            edid = (path / "edid").read_bytes()
            name = path.name.split("-", 1)[1]

            found[name] = {
                "fingerprint": hashlib.sha256(edid).hexdigest()
                               if edid else "",
                "modes": (path / "modes").read_text().splitlines()
            }
        except OSError:
            continue

    return found


def learn():
    connected = hardware()
    identities = load(IDENTITIES)

    for monitor in read():
        device = connected.get(monitor["name"])
        if device and device["fingerprint"] and monitor["description"]:
            identities[device["fingerprint"]] = monitor["description"]

    STATE.mkdir(parents=True, exist_ok=True)

    with tempfile.NamedTemporaryFile(
        mode="w", dir=STATE, delete=False
    ) as f:
        json.dump(identities, f, indent=2)
        temporary = f.name

    os.replace(temporary, IDENTITIES)

    import subprocess
    subprocess.run([
        sys.executable,
        str(Path(__file__).with_name("sync_displays.py"))
    ], check=False)


def resolve():
    connected = hardware()
    identities = load(IDENTITIES)
    displays = load(SETTINGS).get("displays", {})

    if not connected:
        return []

    descriptions = {}

    for name, device in connected.items():
        description = identities.get(device["fingerprint"])
        if not description:
            return []
        descriptions[name] = description

    # Identical descriptions cannot be distinguished safely.
    if len(set(descriptions.values())) != len(descriptions):
        return []

    key = " · ".join(sorted(descriptions.values()))
    profile = displays.get(key)

    if not isinstance(profile, dict):
        return []

    saved = profile.get("monitors", {})
    rules = []

    enabled = [
        name for name, description in descriptions.items()
        if not saved.get(description, {}).get("disabled", False)
    ]

    if not enabled:
        return []

    primary = next(
        (name for name in enabled
         if descriptions[name] == profile.get("primary")),
        enabled[0]
    )

    for name, description in descriptions.items():
        rule = dict(saved.get(description, {}))
        rule["output"] = name

        mode = rule.get("mode", "preferred")

        if re.match(r"^\d+x\d+", mode):
            resolution = mode.split("@")[0]
            if resolution not in connected[name]["modes"]:
                rule["mode"] = "preferred"

        if profile.get("mirror") and name != primary:
            rule["mirror"] = primary
            rule.pop("position", None)
        else:
            rule["mirror"] = "none"

        if rule_chunk(rule) is None:
            return []

        rules.append(rule)

    return rules


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "lua"

    if action == "learn":
        learn()
    elif action == "lua":
        for rule in resolve():
            print(rule_chunk(rule))
    elif action == "json":
        print(json.dumps(resolve()))
    else:
        raise SystemExit("Unknown action")


if __name__ == "__main__":
    main()
