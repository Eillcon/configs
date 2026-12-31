"""Match the single-monitor VM's saved Hyprland mode in SDDM; never restart SDDM."""
import argparse
import configparser
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

from resolve import ROOT, require
from sddm_sync import root_owned
from sddm_theme import sudo

CONFIG_DIR = Path("/etc/sddm.conf.d")
SYSTEM_DIR = Path("/usr/lib/sddm/sddm.conf.d")
LEGACY = Path("/etc/sddm.conf")
CONFIG = CONFIG_DIR / "89-configs-vm-display.conf"
STOCK = Path("/usr/share/sddm/scripts/Xsetup")
MARKER = "# configs: managed VM SDDM display\n"
MODE = re.compile(r"([1-9][0-9]{2,4}x[1-9][0-9]{2,4})@([1-9][0-9]{0,2}(?:\.[0-9]{1,3})?)")
RULE = re.compile(r'hl\.monitor\(\{\s*output\s*=\s*"([^"]*)"\s*,\s*mode\s*=\s*"([^"]*)"\s*,\s*position\s*=\s*"auto"\s*,\s*scale\s*=\s*1\s*\}\)')


def vm_mode(root):
    # Read, never execute, the existing monitor profile. Both aliases describe
    # the same virtual display. Other layouts/scales need a dedicated adapter.
    path = root / "hardware/vm/monitors.lua"
    modes = set()
    fallback = False
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("--"):
            continue
        rule = RULE.fullmatch(line)
        require(rule, f"Unsupported VM monitor rule in {path}: {line}")
        output, mode = rule.groups()
        if not output:
            require(mode == "preferred", "VM fallback must be preferred")
            fallback = True
        else:
            require(output in ("desc:Red Hat Inc. QEMU Monitor", "Virtual-1"),
                    "Unknown VM monitor alias; review the greeter adapter")
            require(mode == "preferred" or MODE.fullmatch(mode), "Unsupported saved VM mode")
            modes.add(mode)
    require(fallback and len(modes) <= 1, "Ambiguous VM monitor modes; review the greeter adapter")
    mode = next(iter(modes), "preferred")
    return MODE.fullmatch(mode).groups() if mode != "preferred" else ("", "")


def script_bytes(mode, rate):
    require((mode, rate) == ("", "") or MODE.fullmatch(f"{mode}@{rate}"),
            "Invalid display mode")
    # All commands are absolute; only validated mode/rate literals are embedded.
    # Use the actual RANDR output name, not the Hyprland connector alias.
    return (f"""#!/bin/sh
# configs: managed VM SDDM Xsetup
/usr/share/sddm/scripts/Xsetup "$@" || exit $?
/usr/bin/systemd-detect-virt --vm --quiet || exit 0
export LC_ALL=C
report() {{ /usr/bin/logger -t configs-sddm-display -- "$*" || :; }}
query=$(/usr/bin/xrandr --query) || {{ report "Cannot inspect outputs; keeping default"; exit 0; }}
output=$(printf '%s\\n' "$query" | /usr/bin/awk '
    $2 == "connected" {{ count++; output=$1 }}
    END {{ if (count == 1) print output }}')
[ -n "$output" ] || {{ report "Not a single connected output; keeping default"; exit 0; }}
mode='{mode}'
rate='{rate}'
if [ -n "$mode" ] && printf '%s\\n' "$query" | /usr/bin/awk -v out="$output" -v mode="$mode" '
    /^[^[:space:]]/ {{ selected = ($1 == out && $2 == "connected") }}
    selected && /^[[:space:]]/ && $1 == mode {{ found=1 }}
    END {{ exit !found }}'; then
    if /usr/bin/xrandr --output "$output" --mode "$mode" --rate "$rate"; then
        report "Selected saved mode $mode@$rate on $output"
        exit 0
    fi
fi
if /usr/bin/xrandr --output "$output" --preferred; then
    report "Selected preferred mode on $output (saved mode unavailable or unset)"
else
    report "Preferred mode failed; keeping existing display mode"
fi
exit 0
""").encode()


def path_for(content):
    return CONFIG_DIR / ("configs-vm-xsetup-" + hashlib.sha256(content).hexdigest()[:20] + ".sh")


def config_bytes(script):
    return (MARKER + f"[X11]\nDisplayCommand={script}\n").encode()


def existing():
    if not CONFIG.exists() and not CONFIG.is_symlink():
        return None
    root_owned(CONFIG)
    content = CONFIG.read_bytes()
    pattern = re.escape(MARKER + f"[X11]\nDisplayCommand={CONFIG_DIR}/configs-vm-xsetup-") + r"[0-9a-f]{20}\.sh\n"
    require(re.fullmatch(pattern, content.decode()), "Refusing to replace unowned SDDM display config")
    return content


def check_backend():
    # Preserve system/user hooks, and don't silently switch display servers.
    paths = sorted(SYSTEM_DIR.glob("*.conf")) + sorted(CONFIG_DIR.glob("*.conf")) + [LEGACY]
    backend = "x11"
    for path in paths:
        if path == CONFIG or not path.exists():
            continue
        cfg = configparser.ConfigParser(interpolation=None, strict=False)
        cfg.optionxform = str
        cfg.read_string(path.read_text())
        backend = cfg.get("General", "DisplayServer", fallback=backend).strip()
        hook = cfg.get("X11", "DisplayCommand", fallback=str(STOCK)).strip()
        require(hook == str(STOCK), f"Custom SDDM DisplayCommand in {path}; review manually")
        if (path.parent == CONFIG_DIR and path.name > CONFIG.name) or path == LEGACY:
            require(not cfg.has_option("X11", "DisplayCommand"),
                    f"Higher-priority SDDM DisplayCommand in {path}; review manually")
    require(backend == "x11", "VM greeter display adapter requires the X11 SDDM backend")
    root_owned(STOCK)
    require(os.access(STOCK, os.X_OK), "Stock Xsetup is not executable")


def check_script(path, content):
    root_owned(path)
    require(path.read_bytes() == content and path.stat().st_mode & 0o111,
            f"Managed Xsetup differs or is not executable: {path}")


def install_atomic(path, content, permissions):
    with tempfile.TemporaryDirectory(prefix="configs-sddm-display-") as temp:
        source = Path(temp) / "content"
        source.write_bytes(content)
        stage = Path(sudo("mktemp", str(CONFIG_DIR / ".configs-display-XXXXXXXX"), capture=True).strip())
        require(stage.parent == CONFIG_DIR and stage.name.startswith(".configs-display-"), "Invalid staging path")
        try:
            sudo("install", "-o", "root", "-g", "root", "-m", permissions, source, stage)
            sudo("mv", "-T", "--", stage, path)
        finally:
            if stage.exists():
                sudo("rm", "--", stage)


def verify(content):
    root_owned(CONFIG_DIR, directory=True)
    check_backend()
    script = path_for(content)
    require(existing() == config_bytes(script), "SDDM display configuration differs; run --apply")
    check_script(script, content)
    print(f"Verified root-owned SDDM display setup: {script}")


def publish(content):
    root_owned(CONFIG_DIR.parent, directory=True)
    if not CONFIG_DIR.exists() and not CONFIG_DIR.is_symlink():
        sudo("install", "-d", "-m", "0755", CONFIG_DIR)
    root_owned(CONFIG_DIR, directory=True)
    previous = existing()
    check_backend()
    script = path_for(content)
    if script.exists() or script.is_symlink():
        check_script(script, content)
    else:
        install_atomic(script, content, "0755")
        check_script(script, content)
    if previous != config_bytes(script):
        require(existing() == previous, "SDDM display configuration changed during installation")
        install_atomic(CONFIG, config_bytes(script), "0644")
    verify(content)
    print("Next greeter will use the selected display profile; no service restarted.")


def rollback():
    if existing() is not None:
        root_owned(CONFIG_DIR, directory=True)
        sudo("rm", "--", CONFIG)
    print("Restored previous SDDM display setup for the next greeter; no service restarted.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", choices=("vm", "desktop", "laptop"), required=False)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--apply", action="store_true")
    modes.add_argument("--verify", action="store_true")
    modes.add_argument("--rollback", action="store_true")
    args = parser.parse_args()
    try:
        require(os.geteuid() != 0, "Run as your normal user; only installation uses sudo")
        if args.rollback:
            rollback()
            return 0
        require(args.profile, "Select a hardware profile")
        if args.profile != "vm":
            # Physical profiles retain the X server's native preferred modes.
            if args.apply:
                rollback()
            elif args.verify:
                require(existing() is None, "Remove the VM-only SDDM display hook with --rollback")
            print("Physical profile: preserve the display server's preferred monitor modes.")
            return 0
        mode, rate = vm_mode(ROOT)
        content = script_bytes(mode, rate)
        if args.apply or args.verify:
            require(subprocess.run(["systemd-detect-virt", "--vm", "--quiet"]).returncode == 0,
                    "VM display adapter requires a virtual machine")
            require(shutil.which("xrandr"), "Missing xorg-xrandr package")
            if args.apply:
                publish(content)
            else:
                verify(content)
        else:
            print("Plan: use saved VM monitor mode " + (f"{mode}@{rate}" if mode else "preferred") +
                  "; fall back to preferred; never change physical/multi-output configurations.")
        return 0
    except (OSError, ValueError, configparser.Error, subprocess.SubprocessError) as exc:
        print(f"SDDM display: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
