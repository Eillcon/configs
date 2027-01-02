"""Install and verify the personal desktop on an existing CachyOS system."""
import argparse
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile

from resolve import ROOT, require, resolve


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def output(*args):
    return run(*args, capture_output=True, text=True).stdout.strip()


def installed_packages():
    return set(output("pacman", "-Qq").splitlines())


def is_vm():
    result = subprocess.run(["systemd-detect-virt", "--vm"], capture_output=True, text=True)
    require(result.returncode in (0, 1), "Cannot determine virtual machine status")
    return result.returncode == 0


def detect_profile(virtual, chassis=Path("/sys/class/dmi/id/chassis_type"), supplies=Path("/sys/class/power_supply")):
    if virtual:
        return "vm"
    # DMI notebook, portable, tablet, convertible and detachable chassis.
    try:
        if chassis.read_text().strip() in {"8", "9", "10", "11", "14", "30", "31", "32"}:
            return "laptop"
    except OSError:
        pass
    for device in supplies.glob("*/type"):
        try:
            if device.read_text().strip() == "Battery":
                return "laptop"
        except OSError:
            pass
    return "desktop"


def dependency_installed(name, installed):
    if name in installed:
        return True
    result = subprocess.run(["pacman", "-T", name], capture_output=True, text=True)
    require(result.returncode in (0, 127), f"Cannot query package dependency: {name}")
    return result.returncode == 0


def repository_has(name):
    result = subprocess.run(["pacman", "-Si", "--", name], capture_output=True, text=True)
    return result.returncode == 0


def make_plan(resolved, virtual, installed):
    profile = resolved["profile"]
    require((profile == "vm") == virtual, "Deployment profile must match detected virtualization")
    native = set(resolved["packages"]["native"])
    aur = set(resolved["packages"]["aur"])
    require(not native & aur, "Conflicting package sources")
    # CachyOS ships some packages that would otherwise be AUR-only on Arch.
    # Prefer the current configured repository, without changing its precedence.
    promoted = {p for p in aur if p not in installed and repository_has(p)}
    native.update(promoted)
    aur.difference_update(promoted)
    missing_aur = sorted(aur - installed)
    if missing_aur:
        native.add("base-devel")
    missing_native = sorted(p for p in native if not dependency_installed(p, installed))
    unavailable = sorted(p for p in missing_native if not repository_has(p))
    return {"profile": profile, "native": sorted(native), "aur": sorted(aur),
            "missing_native": missing_native, "missing_aur": missing_aur,
            "unavailable_native": unavailable, "repository_packages": sorted(promoted)}


def verify_packages(native, aur):
    installed = installed_packages()
    missing = set(aur) - installed
    missing.update(p for p in native if not dependency_installed(p, installed))
    require(not missing, "Missing packages: " + ", ".join(sorted(missing)))


def packages_apply(plan, *, system_updated=False):
    require(not plan["unavailable_native"], "Packages unavailable in configured repositories: " +
            ", ".join(plan["unavailable_native"]))
    if plan["missing_native"] or plan["missing_aur"]:
        # Do not let a legacy configs-owned pacman hook execute as a side effect.
        require(not Path("/etc/pacman.d/hooks/99-configs-limine.hook").exists(),
                "Legacy configs boot hook detected; use a clean CachyOS installation or review migration manually")
        require(confirm("Confirm CachyOS is fully updated and its package databases have not been separately refreshed", accepted=system_updated),
                "Update CachyOS separately before installing desktop packages")
        pending = subprocess.run(["pacman", "-Qu"], capture_output=True, text=True)
        require(pending.returncode in (0, 1) and not pending.stderr.strip(),
                "Unable to check pending distribution updates")
        require(not pending.stdout.strip(), "Pending system updates; update CachyOS separately first")
    if plan["missing_native"]:
        # No database refresh, full upgrade, repo changes or forced replacements.
        # Users must first update the OS using its own package-management workflow.
        run("sudo", "pacman", "-S", "--needed", "--", *plan["missing_native"])
    verify_packages(plan["native"], [])
    install_aur(plan["missing_aur"])
    verify_packages(plan["native"], plan["aur"])


def install_aur(packages):
    for name in packages:
        if name in installed_packages():
            continue
        with tempfile.TemporaryDirectory(prefix="configs-aur-") as temp:
            source = Path(temp) / name
            run("git", "clone", "--", f"https://aur.archlinux.org/{name}.git", str(source))
            # Read published metadata as data; never source PKGBUILD before
            # the user has reviewed it. Stable selected AUR modules use .SRCINFO.
            metadata = (source / ".SRCINFO").read_text()
            fields = {}
            for line in metadata.splitlines():
                key, sep, value = line.strip().partition(" = ")
                if sep and key in ("pkgver", "pkgrel", "epoch") and key not in fields:
                    fields[key] = value
            require("pkgver" in fields and "pkgrel" in fields, f"Missing AUR version metadata for {name}")
            version = (fields.get("epoch", "0") + ":" if fields.get("epoch", "0") != "0" else "") + fields["pkgver"] + "-" + fields["pkgrel"]
            require(sys.stdin.isatty(), f"AUR build {name} requires interactive source review")
            print(f"Review every build file in {source} (including PKGBUILD and install scripts); published version {version}.")
            require(input(f"Build {name} as your normal user? [y/N] ").strip().lower() == "y",
                    f"AUR build declined for {name}; re-run to resume")
            run("makepkg", "--syncdeps", "--install", "--needed", cwd=source)
        verify_packages([], [name])


def confirm(message, *, accepted=False):
    if accepted:
        return True
    require(sys.stdin.isatty(), message + " (requires explicit authorization in noninteractive mode)")
    return input(message + " [y/N] ").strip().lower() in ("y", "yes")


def approve_missing_packages(plan, *, accepted=False):
    # Invoking cpull/install already authorizes normal managed-file sync.
    # Ask only when there is a new package transaction to review.
    if plan["missing_native"] or plan["missing_aur"]:
        require(confirm("Install the missing desktop packages listed above?", accepted=accepted),
                "Installation declined")
    require(not plan["missing_aur"] or sys.stdin.isatty(), "AUR review requires interactive terminal")


def deploy_home(home, profile, *, verify=False, replace=False):
    import deploy
    if verify:
        deploy.execute(home, profile, "verify")
        return
    try:
        deploy.execute(home, profile, "apply", replace, live=True, provision_sddm=True)
    except ValueError as exc:
        if replace or not str(exc).startswith("Existing or locally modified file:"):
            raise
        print(exc, file=sys.stderr)
        deploy.execute(home, profile, "diff")
        require(confirm("Replace the differing managed files shown above? Private backups will be retained"),
                "Existing home configuration preserved; deployment declined")
        deploy.execute(home, profile, "apply", True, live=True, provision_sddm=True)


def graphical_preflight():
    link = Path("/etc/systemd/system/display-manager.service")
    require(not link.is_symlink() or link.resolve().name == "sddm.service",
            "Another display manager is configured; choose SDDM through CachyOS first")


def graphical(profile, *, verify=False):
    tools = Path(__file__).parent
    if verify:
        run(sys.executable, str(tools / "sddm_theme.py"), "--verify")
        run(sys.executable, str(tools / "sddm_display.py"), "--profile", profile, "--verify")
        run("systemctl", "is-enabled", "sddm.service")
        require(output("systemctl", "get-default") == "graphical.target", "Default target differs")
    else:
        run(sys.executable, str(tools / "session_setup.py"), "--profile", profile, "--apply")
        require(output("systemctl", "get-default") == "graphical.target", "Default target differs")


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog="Shell wrapper also accepts --pull.")
    parser.add_argument("--profile", choices=("vm", "desktop", "laptop"))
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--dry-run", action="store_true")
    modes.add_argument("--apply", action="store_true", help="Default mode")
    modes.add_argument("--verify", action="store_true")
    parser.add_argument("--accept-candidate", action="store_true", help="Authorize installation of missing selected packages")
    parser.add_argument("--system-updated", action="store_true", help="Confirm the OS is fully updated before installing missing packages")
    parser.add_argument("--replace-existing", action="store_true", help="Authorize replacing differing managed files with private backups")
    args = parser.parse_args()
    results = []

    def stage(name, action):
        print(f"\n--- {name} ---", flush=True)
        try:
            warnings = action() or []
            for warning in warnings:
                print("DEFERRED:", warning, file=sys.stderr)
            results.append((name, "DEFERRED: " + "; ".join(warnings) if warnings else "OK"))
            return True
        except (ValueError, OSError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as exc:
            results.append((name, "FAILED: " + str(exc)))
            print(f"{name}: {exc}", file=sys.stderr)
            return False

    try:
        require(os.geteuid() != 0, "Run as your normal user, not root")
        require(platform.freedesktop_os_release().get("ID") == "cachyos" and platform.machine() == "x86_64",
                "Existing x86_64 CachyOS installation required")
        require(not (args.verify or args.dry_run) or not args.replace_existing, "--replace-existing requires apply")
        import deploy
        import system_reconcile
        import quickshell_compat
        virtual = is_vm()
        profile = args.profile or detect_profile(virtual)
        resolved = resolve(ROOT, profile)
        plan = make_plan(resolved, virtual, installed_packages())
        print(json.dumps(plan, indent=2), flush=True)
        if args.dry_run:
            return int(bool(plan["unavailable_native"]))
        require(not plan["unavailable_native"], "Required desktop packages unavailable; check CachyOS repositories")
        home = deploy.safe_live_home(profile)
        graphical_preflight()
        if not args.verify:
            require(shutil.which("sudo"), "Configure sudo for this account first")
            approve_missing_packages(plan, accepted=args.accept_candidate)
            if not stage("Desktop packages", lambda: packages_apply(plan, system_updated=args.system_updated)):
                return 1
        elif not stage("Desktop packages", lambda: verify_packages(plan["native"], plan["aur"])):
            return 1
        if "quickshell" in plan["native"]:
            def check_quickshell():
                quickshell_compat.reconcile(repair=not args.verify)
            if not stage("Quickshell Qt compatibility", check_quickshell):
                return 1
        if not stage("Chezmoi deployment", lambda: deploy_home(home, profile, verify=args.verify, replace=args.replace_existing)):
            return 1
        if stage("Graphical login", lambda: graphical(profile, verify=args.verify)) and not args.verify:
            deploy.state_file(deploy.state_path(home) / "sddm-sync-error.txt").unlink(missing_ok=True)
        stage("Login shell", lambda: system_reconcile.login_shell(resolved, verify=args.verify))
        stage("Mise runtime configuration", lambda: system_reconcile.mise(resolved, home, verify=args.verify))
        stage("Desktop services", lambda: system_reconcile.services(plan, verify=args.verify))
        if not args.verify:
            stage("Committed home verification", lambda: deploy_home(home, profile, verify=True))
        return int(any(value.startswith("FAILED") for _, value in results))
    except (ValueError, OSError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as exc:
        results.append(("Preflight", "FAILED: " + str(exc)))
        print(f"Installation error: {exc}", file=sys.stderr)
        return 1
    finally:
        if results:
            print("\n=== Desktop reconciliation report ===", flush=True)
            for name, value in results:
                print(f"{name}: {value}", flush=True)
            print("OS provisioning remains the responsibility of CachyOS. No automatic reboot.", flush=True)


if __name__ == "__main__":
    sys.exit(main())
