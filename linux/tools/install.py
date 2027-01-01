"""Desktop-only reconciliation for an existing CachyOS installation."""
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


def missing_packages(native, aur):
    installed = installed_packages()
    missing_native = sorted(name for name in set(native) - installed
                            if subprocess.run(["pacman", "-T", name], capture_output=True).returncode != 0)
    return missing_native, sorted(set(aur) - installed)


def make_plan(resolved):
    native = set(resolved["packages"]["native"])
    aur = set(resolved["packages"]["aur"])
    missing_native, missing_aur = missing_packages(native, aur)
    if missing_aur:
        native.add("base-devel")
        missing_native, missing_aur = missing_packages(native, aur)
    return {"native": sorted(native), "aur": sorted(aur),
            "missing_native": missing_native, "missing_aur": missing_aur}


def packages_apply(plan):
    if plan["missing_native"]:
        # Use the host's existing repository configuration and current databases.
        # Never refresh databases independently or perform a system upgrade.
        run("sudo", "pacman", "-S", "--needed", "--", *plan["missing_native"])
    verify_packages(plan["native"], [])
    install_aur(plan["missing_aur"])
    verify_packages(plan["native"], plan["aur"])


def verify_packages(native, aur):
    installed = installed_packages()
    missing = set(aur) - installed
    for name in set(native) - installed:
        result = subprocess.run(["pacman", "-T", name], capture_output=True, text=True)
        if result.returncode != 0:
            missing.add(name)
    require(not missing, "Missing packages: " + ", ".join(sorted(missing)))


def install_aur(packages):
    for name in packages:
        with tempfile.TemporaryDirectory(prefix="configs-aur-") as temp:
            source = Path(temp) / name
            run("git", "clone", "--", f"https://aur.archlinux.org/{name}.git", str(source))
            # Compare published metadata as data; never source PKGBUILD before
            # the user has reviewed it. Stable selected AUR modules use .SRCINFO.
            metadata = (source / ".SRCINFO").read_text()
            fields = {}
            for line in metadata.splitlines():
                key, sep, value = line.strip().partition(" = ")
                if sep and key in ("pkgver", "pkgrel", "epoch") and key not in fields:
                    fields[key] = value
            require("pkgver" in fields and "pkgrel" in fields, f"Missing AUR version metadata for {name}")
            version = (fields.get("epoch", "0") + ":" if fields.get("epoch", "0") != "0" else "") + fields["pkgver"] + "-" + fields["pkgrel"]
            if name in installed_packages():
                current = output("pacman", "-Q", name).split(maxsplit=1)[1]
                if int(output("vercmp", current, version)) >= 0:
                    print(f"AUR {name}: current ({current})")
                    continue
            require(sys.stdin.isatty(), f"AUR build/update {name} requires interactive source review")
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


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog="Shell wrapper also accepts --pull to fast-forward the checkout before applying.")
    parser.add_argument("--profile", choices=("vm", "desktop", "laptop"), help="Override automatic hardware detection")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--dry-run", action="store_true")
    modes.add_argument("--apply", action="store_true", help="Reconcile desktop (default when no mode is given)")
    modes.add_argument("--verify", action="store_true")
    parser.add_argument("--accept-candidate", action="store_true", help="Authorize the package/application plan")
    parser.add_argument("--replace-existing", action="store_true", help="Authorize replacing conflicting managed home files with backups")
    args = parser.parse_args()
    apply = not (args.dry_run or args.verify)
    results = []
    def stage(name, action):
        print(f"\n--- {name} ---", flush=True)
        try:
            warning = action()
            if warning:
                warnings = warning if isinstance(warning, list) else [warning]
                for item in warnings:
                    print("DEFERRED:", item, file=sys.stderr)
                results.append((name, "DEFERRED: " + "; ".join(warnings)))
            else:
                results.append((name, "OK"))
            return True
        except (ValueError, OSError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as exc:
            results.append((name, "FAILED: " + str(exc)))
            print(f"{name}: {exc}", file=sys.stderr)
            return False
    try:
        require(os.geteuid() != 0, "Run as your normal user, not root")
        require(platform.freedesktop_os_release().get("ID") == "cachyos" and platform.machine() == "x86_64",
                "Existing x86_64 CachyOS installation required")
        require(apply or not args.replace_existing, "Replacement requires apply")
        import deploy
        import system_reconcile
        virtual = is_vm()
        profile = args.profile or detect_profile(virtual)
        require((profile == "vm") == virtual, "Deployment profile must match detected virtualization")
        resolved = resolve(ROOT, profile)
        plan = make_plan(resolved)
        plan["profile"] = profile
        print(json.dumps(plan, indent=2), flush=True)
        if args.dry_run:
            print("Read-only desktop plan; CachyOS owns OS updates and hardware configuration.")
            return 0
        home = deploy.safe_live_home(profile)
        require(shutil.which("sudo"), "sudo required; configure admin privileges first")
        if apply:
            if plan["missing_native"] or plan["missing_aur"]:
                require(confirm("Install missing desktop packages using the current CachyOS package databases? Update CachyOS separately first; decline any package removal or replacement",
                                accepted=args.accept_candidate), "Installation declined")
                require(not plan["missing_aur"] or sys.stdin.isatty(), "AUR review requires interactive terminal")
            if not stage("Desktop packages", lambda: packages_apply(plan)):
                return 1
        elif not stage("Desktop packages", lambda: verify_packages(plan["native"], plan["aur"])):
            return 1
        # Publish committed login appearance after the home deployment.
        home_ok = stage("Chezmoi deployment", lambda: deploy_home(home, profile, verify=args.verify, replace=args.replace_existing))
        if home_ok:
            if deploy.sddm_selected():
                def graphical():
                    if args.verify:
                        run(sys.executable, str(Path(__file__).with_name("sddm_theme.py")), "--verify")
                        run(sys.executable, str(Path(__file__).with_name("sddm_display.py")), "--profile", profile, "--verify")
                    else:
                        run(sys.executable, str(Path(__file__).with_name("sddm_theme.py")), "--apply")
                        run(sys.executable, str(Path(__file__).with_name("sddm_display.py")), "--profile", profile, "--apply")
                        deploy.state_file(deploy.state_path(home) / "sddm-sync-error.txt").unlink(missing_ok=True)
                stage("Graphical login", graphical)
            stage("Login shell", lambda: system_reconcile.login_shell(resolved, verify=args.verify))
            stage("Mise runtime configuration", lambda: system_reconcile.mise(resolved, home, verify=args.verify))
        else:
            results.append(("Graphical login, shell and Mise", "SKIPPED: home deployment failed"))
        stage("System and user services", lambda: system_reconcile.services(plan, verify=args.verify))
        # Publish errors from the transactional home commit cannot be silently
        # swallowed by the installer. Subsequent successful verification clears
        # the advisory log after the trusted system publisher has been repaired.
        if home_ok and not args.verify:
            stage("Committed home verification", lambda: deploy_home(home, profile, verify=True))
        return int(any(value.startswith(("FAILED", "SKIPPED")) for _, value in results))
    except (ValueError, OSError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as exc:
        results.append(("Preflight", "FAILED: " + str(exc)))
        print(f"Installation error: {exc}", file=sys.stderr)
        return 1
    finally:
        if results:
            print("\n=== Reconciliation report ===", flush=True)
            for name, value in results:
                print(f"{name}: {value}", flush=True)
            print("CachyOS system configuration and boot settings were not managed.", flush=True)


if __name__ == "__main__":
    sys.exit(main())
