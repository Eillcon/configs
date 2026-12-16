"""Check the approved bindings without contacting a live session."""
from pathlib import Path
import re
import sys

config = Path(sys.argv[1]).read_text()
variables = {}
bindings = {}
for line in config.splitlines():
    var = re.fullmatch(r"var=([^,]+),(.+)", line)
    if var:
        variables[var[1]] = var[2]
        continue
    match = re.fullmatch(r"(bindr?)=([^,]+),([^,]+),(.+)", line)
    if not match:
        continue
    mode, modifiers, key, action = match.groups()
    modifiers = re.sub(r"\$\{(\w+)\}", lambda m: variables[m[1]], modifiers)
    chord = mode, tuple(sorted(modifiers.upper().split("+"))), key.lower()
    assert chord not in bindings, f"Duplicate binding: {chord}"
    bindings[chord] = action.rstrip(",")

def check(modifiers, key, action, mode="bind"):
    chord = mode, tuple(sorted(modifiers.split("+"))), key.lower()
    assert bindings.get(chord) == action, f"Missing or incorrect binding: {chord}"

# The approved defaults are configurable; verify the actions using the declared
# leaders rather than rejecting a deliberate later modifier-group change.
desktop, window = variables["desktop_leader"], variables["window_leader"]
for i in range(1, 10):
    check(desktop, str(i), f"view,{i},0")
    check(window, str(i), f"tag,{i},0")
    check(window+"+SHIFT", str(i), f"tagsilent,{i},0")
for key, direction, resize in (("Left","left","-50,+0"),("Right","right","+50,+0"),("Up","up","+0,-50"),("Down","down","+0,+50")):
    check(window,key,"focusdir,"+direction)
    check(window+"+SHIFT",key,"move_client,"+direction)
    check(window+"+CTRL",key,"resizewin,"+resize)
for key, action in (("q","killclient"),("f","togglefloating"),("m","togglemaximizescreen"),("n","minimized"),("Tab","toggleoverview")):
    check(window,key,action)
check(desktop,"q","killclient")
check(window+"+SHIFT","f","togglefullscreen")
check(window+"+SHIFT","n","restore_minimized")
check(desktop,"Tab","toggleworkspaceoverview,all")
check(desktop+"+SHIFT","Tab","spawn,quickshell ipc call desktop layouts")
for key, action in (("Return","foot"),("e","foot -- yazi"),("b","brave"),("v","quickshell ipc call desktop tool clipboard"),("s","quickshell ipc call desktop screenshot"),("l","hyprlock --immediate-render --no-fade-in"),("space","quickshell ipc call desktop controls"),("n","quickshell ipc call desktop notifications"),("t","quickshell ipc call desktop themes"),("slash","quickshell ipc call desktop shortcuts"),("p","quickshell ipc call desktop power")):
    check(desktop,key,"spawn,"+action)
check(desktop+"+SHIFT","s","spawn,quickshell ipc call desktop tool recording")
for key in ("Super_L","Super_R"):
    check("SUPER",key,"spawn,quickshell ipc call desktop launcher","bindr")
check(desktop+"+CTRL","r","reload_config")
check(desktop+"+CTRL+SHIFT","q","quit")
assert not any(a.split(",")[0] in {"switch_layout","overcircle"} for a in bindings.values())
print(f"Approved keymap: {len(bindings)} unique bindings; all required chords present")
