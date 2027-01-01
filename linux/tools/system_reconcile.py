"""Non-destructive service, shell and user-runtime reconciliation."""
from pathlib import Path
import os
import pwd
import shutil
import subprocess
import tomllib
from resolve import require

def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)

def status(*args):
    result = subprocess.run(args, text=True, capture_output=True)
    return result.stdout.strip()

def enabled(unit, user=False):
    return status("systemctl", *(("--user",) if user else ()), "is-enabled", unit) == "enabled"

def active(unit):
    return status("systemctl", "is-active", unit) == "active"

def ensure_enabled(unit, *, user=False, verify=False):
    if enabled(unit, user):
        return
    require(not verify, f"Service not enabled: {unit}")
    prefix = ("systemctl", "--user") if user else ("sudo", "systemctl")
    run(*prefix, "enable", unit)
    require(enabled(unit, user), f"Service could not be enabled: {unit}")

def services(plan, *, verify=False):
    packages = set(plan["native"])
    warnings = []
    # Never disable a working network manager or change the active network.
    if "networkmanager" in packages:
        others = [x for x in ("systemd-networkd.service", "dhcpcd.service", "connman.service")
                  if active(x) or enabled(x)]
        if others:
            warnings.append("NetworkManager not enabled automatically; existing network services preserved: " + ", ".join(others))
        else:
            ensure_enabled("NetworkManager.service", verify=verify)
    if "bluez" in packages:
        ensure_enabled("bluetooth.service", verify=verify)
    for package, unit in (("pipewire", "pipewire.socket"),
                          ("pipewire-pulse", "pipewire-pulse.socket"),
                          ("wireplumber", "wireplumber.service")):
        if package in packages:
            ensure_enabled(unit, user=True, verify=verify)
    # UPower, polkit and power-profiles-daemon are D-Bus/systemd activated;
    # no forced starts or global user-service overrides.
    return warnings

def login_shell(resolved, *, verify=False):
    command = resolved["launch_argv"]["shell"][0]
    shell = shutil.which(command)
    require(shell and Path(shell).is_absolute(), "Selected login shell executable missing")
    require(shell in Path("/etc/shells").read_text().splitlines(), f"Selected shell not listed in /etc/shells: {shell}")
    account = pwd.getpwuid(os.getuid())
    if account.pw_shell == shell or Path(account.pw_shell).resolve() == Path(shell).resolve():
        return
    require(not verify, f"Login shell differs: {account.pw_shell}")
    run("sudo", "chsh", "-s", shell, account.pw_name)
    require(Path(pwd.getpwuid(os.getuid()).pw_shell).resolve() == Path(shell).resolve(), "Login shell update did not verify")

def mise(resolved, home, *, verify=False):
    if "mise" not in resolved["selected"]:
        return
    config = home / ".config/mise/config.toml"
    data = tomllib.loads(config.read_text())
    # The current canonical config has no requested runtimes. Avoid invoking
    # installation for unrelated project or local configuration.
    if not data.get("tools"):
        print("Mise configured; no runtimes selected.")
        return
    env = dict(os.environ, MISE_CONFIG_FILE=str(config))
    run("mise", "ls" if verify else "install", cwd=home, env=env)
