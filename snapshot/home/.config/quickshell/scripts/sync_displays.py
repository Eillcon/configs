#!/usr/bin/env python3

import json
import os
import tempfile
from pathlib import Path

from display_startup import SETTINGS, IDENTITIES, load

target = Path("/var/lib/impasto/appearance")

data = {
    "displays": load(SETTINGS).get("displays", {}),
    "identities": load(IDENTITIES)
}

with tempfile.NamedTemporaryFile(
    mode="w", dir=target, delete=False
) as f:
    json.dump(data, f, indent=2)
    temporary = f.name

os.chmod(temporary, 0o644)
os.replace(temporary, target / "displays.json")
