#!/usr/bin/python3

import hashlib
import json
import os
import re
import stat
import subprocess
from pathlib import Path

STATE = "/var/lib/impasto/appearance/displays.json"


def main():
    fd = os.open(
        STATE,
        os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
    )

    with os.fdopen(fd) as f:
        info = os.fstat(f.fileno())
        if not stat.S_ISREG(info.st_mode):
            return
        if info.st_size > 1048576:
            return
        data = json.loads(f.read(1048576))

    identities = data.get("identities", {})
    displays = data.get("displays", {})
    connected = {}

    for path in Path("/sys/class/drm").glob("card*-*"):
        try:
            if (path / "status").read_text().strip() != "connected":
                continue

            edid = (path / "edid").read_bytes()
            if not edid:
                return

            fingerprint = hashlib.sha256(edid).hexdigest()
            description = identities.get(fingerprint)

            if not description:
                return

            name = path.name.split("-", 1)[1]

            connected[name] = {
                "description": description,
                "modes": (path / "modes").read_text().splitlines()
            }

        except OSError:
            return

    if not connected:
        return

    descriptions = [
        m["description"] for m in connected.values()
    ]

    if len(set(descriptions)) != len(descriptions):
        return

    key = " · ".join(sorted(descriptions))
    profile = displays.get(key, {})
    saved = profile.get("monitors", {})

    query = subprocess.run(
        ["/usr/bin/xrandr", "--query"],
        capture_output=True,
        text=True,
        timeout=5
    ).stdout

    outputs = set(re.findall(
        r"^(\S+) connected\b", query, re.M
    ))

    for name, monitor in connected.items():
        if name not in outputs:
            continue

        rule = saved.get(monitor["description"], {})
        mode = rule.get("mode", "")

        match = re.fullmatch(
            r"(\d{1,5}x\d{1,5})(?:@(\d{1,4}(?:\.\d{1,3})?))?",
            mode
        )

        if not match:
            continue

        resolution, rate = match.groups()

        if resolution not in monitor["modes"]:
            continue

        args = [
            "/usr/bin/xrandr",
            "--output", name,
            "--mode", resolution
        ]

        if rate:
            args.extend(["--rate", rate])

        subprocess.run(args, timeout=5)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print("SDDM display profile:", error)
