"""Explicit graphical login provisioning; never start or restart the active session."""
import argparse
import subprocess
import sys
from pathlib import Path
from system_reconcile import status

def run(*args):
    subprocess.run(args, check=True)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--apply", action="store_true")
    p.add_argument("--profile", choices=("vm", "desktop", "laptop"))
    args = p.parse_args()
    try:
        run("pacman", "-Q", "sddm", "uwsm", "hyprlock", "hypridle")
        if not Path("/usr/share/wayland-sessions/hyprland-uwsm.desktop").is_file():
            raise RuntimeError("Hyprland UWSM session entry missing")
        link = Path("/etc/systemd/system/display-manager.service")
        if link.is_symlink() and link.resolve().name != "sddm.service":
            raise RuntimeError("Another display manager is configured; review manually")
        if args.apply:
            theme = str(Path(__file__).with_name("sddm_theme.py"))
            try:
                run(sys.executable, theme, "--apply")
            except subprocess.CalledProcessError:
                # Repair an incomplete publisher/policy installation, then verify.
                run(sys.executable, theme, "--install-sync")
            if args.profile:
                run(sys.executable, str(Path(__file__).with_name("sddm_display.py")), "--profile", args.profile, "--apply")
            # Avoid asking for sudo on every routine deployment. Only
            # repair systemd settings which actually differ.
            if status("systemctl", "is-enabled", "sddm.service") != "enabled":
                run("sudo", "systemctl", "enable", "sddm.service")
            if status("systemctl", "get-default") != "graphical.target":
                run("sudo", "systemctl", "set-default", "graphical.target")
            run("systemctl", "is-enabled", "sddm.service")
        else:
            print("Plan: install lock-style SDDM theme and enable SDDM for next boot; select Hyprland (UWSM) at login.")
        return 0
    except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
        print(exc, file=sys.stderr)
        return 1

if __name__ == "__main__":
    sys.exit(main())
