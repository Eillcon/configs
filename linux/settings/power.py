"""Run a confirmed session action and report failures, never use a shell."""
import os
import subprocess
import sys

ACTIONS = {
    "logout": ["hyprctl","dispatch","hl.dsp.exit()"],
    "suspend": ["systemctl","suspend"],
    "reboot": ["systemctl","reboot"],
    "poweroff": ["systemctl","poweroff"],
}

def run(action, runner=subprocess.run):
    if action not in ACTIONS:
        raise ValueError("Unknown session action")
    command = ACTIONS[action]
    if action == "logout":
        active = runner(["systemctl", "--user", "is-active", "--quiet", "wayland-wm@hyprland.desktop.service"], capture_output=True, text=True, timeout=5)
        if active.returncode == 0:
            command = ["uwsm", "stop"]
        elif active.returncode not in (3, 4):
            raise RuntimeError("Unable to determine UWSM session state")
    result = runner(command, capture_output=True, text=True, timeout=20)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip() or f"Exit status {result.returncode}")

def main():
    if len(sys.argv)!=2 or sys.argv[1] not in ACTIONS: return 2
    try:
        run(sys.argv[1])
    except (OSError,RuntimeError,subprocess.SubprocessError) as exc:
        subprocess.run(["notify-send","-a","Power menu","Session action failed",str(exc)[:500]],check=False)
        return 1
    return 0

if __name__=="__main__": sys.exit(main())
