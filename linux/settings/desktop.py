"""Canonical desktop behavior defaults and typed editable settings."""
import json
import re
from resolve import require
from shortcuts import unique_pairs

LAYOUTS = ("dwindle", "master", "scrolling")

def item(key, label, kind, default, description, **kwargs):
    return dict(key=key, label=label, kind=kind, default=default, description=description, **kwargs)

FIELDS = [
    item("workspaceCount", "Workspace count", "integer", 10, "Numbered workspaces, from 1 to 10. Move or close windows above the new limit first.", minimum=1, maximum=10, step=1, control="stepper"),
    item("workspaceAppearance", "Workspace indicators", "choice", "dots", "Choose dots, numbers or custom labels on the panel.", choices=["dots","numbers","labels"], control="select"),
    item("followMouse", "Focus behaviour", "choice", "follow mouse", "Choose whether focus follows the pointer or requires a click.", choices=["follow mouse","click to focus"], control="select"),
    item("resizeIncrement", "Keyboard resize increment", "integer", 40, "Pixels per keyboard resize step.", minimum=5, maximum=200, step=5, unit="px", control="slider"),
    item("resizeOnBorder", "Resize from window edges", "boolean", True, "Resize by dragging the border.", control="switch"),
    item("keyboardLayout", "Keyboard layout", "choice", "gb", "XKB layout code. Choose a supported keyboard layout.", choices=["gb","us","de","fr","es","it","pt","nl","se","no","dk","fi","pl","jp"], control="select"),
    item("repeatDelay", "Key repeat delay", "integer", 300, "Delay before held keys repeat.", minimum=100, maximum=1000, step=10, unit="ms", control="slider"),
    item("repeatRate", "Key repeat speed", "integer", 40, "Number of repeated key events per second.", minimum=10, maximum=100, step=1, unit="Hz", control="slider"),
    item("pointerSensitivity", "Pointer sensitivity", "decimal", 0, "Compositor pointer sensitivity.", minimum=-1, maximum=1, step=.05, control="slider"),
    item("accelProfile", "Pointer acceleration", "choice", "flat", "Flat uses constant acceleration; adaptive responds to movement speed.", choices=["flat","adaptive"], control="select"),
    item("naturalScroll", "Natural touchpad scrolling", "boolean", True, "Reverse the traditional touchpad scrolling direction.", control="switch"),
]
for i in range(1, 11):
    FIELDS.extend([
        item(f"name{i}", f"Workspace {i} label", "string", "", "Optional custom panel and overview label.", control="text", pattern=r"^[^\x00-\x1f\x7f]{0,24}$", advanced=True),
        item(f"layout{i}", f"Workspace {i} layout", "choice", "default", "Individual layout or inherit the global default.", choices=["default",*LAYOUTS], control="select", advanced=True),
    ])
SPECS = {f["key"]: f for f in FIELDS}
DEFAULTS = {key: f["default"] for key, f in SPECS.items()}

def validate(source):
    require(isinstance(source, dict) and source.keys() <= SPECS.keys(), "Unknown desktop settings")
    for key, value in source.items():
        spec = SPECS[key]
        kind = spec["kind"]
        if kind == "integer": ok = type(value) is int and spec["minimum"] <= value <= spec["maximum"]
        elif kind == "decimal": ok = type(value) in (int, float) and spec["minimum"] <= value <= spec["maximum"]
        elif kind == "boolean": ok = type(value) is bool
        elif kind == "choice": ok = value in spec["choices"]
        else: ok = isinstance(value, str) and re.fullmatch(spec["pattern"], value) is not None
        require(ok, f"Invalid desktop setting: {key}")
    return {**DEFAULTS, **source}

def load(root):
    from targets import regular_source
    return validate(json.loads(regular_source(root, "linux/desktop.json").read_text(), object_pairs_hook=unique_pairs))
