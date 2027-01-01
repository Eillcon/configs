"""Unified Arch reconciliation: packages, boot, home deployment and services."""
import argparse
import json
import os
from pathlib import Path
import platform
import shlex
import shutil
import subprocess
import sys
import tempfile

from resolve import ROOT, require, resolve
import repositories

STOCK_KERNELS = {"linux", "linux-lts"}
CACHY_KERNELS = {"linux-cachyos", "linux-cachyos-lts", "linux-cachyos-rt-bore", "linux-cachyos-rt-bore-lto"}
SUPPORTED_KERNELS = STOCK_KERNELS | CACHY_KERNELS
RTX_4060_TI = {"0x2803", "0x2805"}


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def output(*args):
    return run(*args, capture_output=True, text=True).stdout.strip()


def installed_packages():
    return set(output("pacman", "-Qq").splitlines())


def gpu_devices(root=Path("/sys/bus/pci/devices")):
    devices = set()
    for p in root.iterdir():
        if (p / "class").read_text().strip().startswith("0x03"):
            devices.add(((p / "vendor").read_text().strip().lower(),
                         (p / "device").read_text().strip().lower()))
    return devices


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


def installed_kernels(installed, root=Path("/usr/lib/modules")):
    return {p.parent.name: p.read_text().strip()
            for p in root.glob("*/pkgbase") if p.read_text().strip() in installed}


def needs_multilib(packages):
    return "steam" in packages or any(p.startswith("lib32-") for p in packages)


def make_plan(plan, devices, virtual, installed, kernels):
    native = set(plan["packages"]["native"])
    aur = set(plan["packages"]["aur"])
    selected = set(plan["system"]["kernels"])
    require(selected <= SUPPORTED_KERNELS, "Unsupported kernel policy")
    vendors = {v for v, _ in devices}
    if plan["profile"] == "vm":
        require(virtual, "VM profile requires detected virtual machine")
        require("0x10de" not in vendors and "nvidia-utils" not in native,
                "VM profile does not support NVIDIA passthrough")
    else:
        require(not virtual, "Select VM profile on virtual hardware")
        require(devices and vendors <= {"0x8086", "0x1002", "0x10de"},
                "Unknown graphics device; review hardware selection")
        require("nvidia-utils" not in native or "0x10de" in vendors,
                "Desktop profile includes NVIDIA packages but no NVIDIA GPU detected")
        multi = needs_multilib(native)
        for vendor, driver in (("0x8086", "vulkan-intel"), ("0x1002", "vulkan-radeon")):
            if vendor in vendors:
                native.update(("mesa", driver))
                if multi:
                    native.update(("lib32-mesa", "lib32-" + driver))
        if "0x10de" in vendors:
            ids = {d for v, d in devices if v == "0x10de"}
            require(ids <= RTX_4060_TI, "NVIDIA device not approved: " + ", ".join(sorted(ids)))
            require(not installed & ({"nvidia", "nvidia-lts", "nvidia-dkms", "nvidia-open", "nvidia-open-lts"} | {k + "-nvidia-open" for k in CACHY_KERNELS}),
                    "Existing incompatible NVIDIA module policy; review manually, no automatic removal")
            all_kernels = set(kernels.values()) | selected
            require(all_kernels and all_kernels <= SUPPORTED_KERNELS,
                    "Unknown installed kernel; cannot safely plan NVIDIA DKMS")
            native.update({"nvidia-utils", "nvidia-open-dkms", *(k + "-headers" for k in all_kernels)})
            if multi:
                native.add("lib32-nvidia-utils")
    if aur:
        native.add("base-devel")
    require(not native & aur, "Conflicting native/AUR package sources")
    return {"native": sorted(native), "aur": sorted(aur), "kernels": plan["system"]["kernels"],
            "multilib": needs_multilib(native), "gpu": sorted(devices), "virtual": virtual}


def configured_repos():
    return repositories.repo_order()


def kernel_source_ready(plan, repos):
    selected = set(plan["kernels"])
    if not selected & CACHY_KERNELS:
        return True
    return ("cachyos" in repos and ("linux-cachyos-rt-bore-lto" not in selected
            or bool(set(repos) & {"cachyos-v3", "cachyos-v4"})))


def native_targets(plan, repos):
    # Generic repository has lower precedence but selected kernel packages are
    # always explicitly addressed. Optimized RT-LTO requires separately reviewed repo.
    result = []
    for pkg in plan["native"]:
        # Explicitly qualify the confirmed header build dependency; do not elevate
        # the entire CachyOS repository or bypass version checks.
        if pkg == "pahole" and "linux-cachyos-headers" in plan["native"]:
            result.append("cachyos/pahole")
        elif pkg == "cachyos-keyring" or any(pkg in {k, k+"-headers"} for k in CACHY_KERNELS):
            if pkg.startswith("linux-cachyos-rt-bore-lto"):
                source = next((r for r in repos if r in {"cachyos-v3", "cachyos-v4"}), None)
                require(source, "RT-Bore-LTO needs separately reviewed optimized repository")
            else:
                source = "cachyos"
            result.append(source + "/" + pkg)
        else:
            result.append(pkg)
    return result


def boot_preflight():
    # Guard the common separate boot/ESP mount points. No bootloader edits.
    for mount in ("/boot", "/efi", "/boot/efi"):
        listed = subprocess.run(["findmnt", "--fstab", "--mountpoint", mount, "--noheadings"],
                                capture_output=True, text=True)
        require(listed.returncode in (0, 1), f"Cannot inspect fstab mount {mount}")
        if listed.returncode == 0:
            active = subprocess.run(["findmnt", "--mountpoint", mount, "--noheadings"],
                                    capture_output=True, text=True)
            require(active.returncode == 0, f"Required boot filesystem not mounted: {mount}")


def verify_packages(native, aur):
    installed = installed_packages()
    missing = set(aur) - installed
    for name in set(native) - installed:
        result = subprocess.run(["pacman", "-T", name], capture_output=True, text=True)
        if result.returncode != 0:
            missing.add(name)
    require(not missing, "Missing packages: " + ", ".join(sorted(missing)))


def verify_kernels(plan):
    releases = installed_kernels(installed_packages())
    require(set(plan["kernels"]) <= set(releases.values()),
            "Selected kernel module trees not found; do not reboot before review")
    if "nvidia-utils" in plan["native"]:
        version = output("pacman", "-Q", "nvidia-utils").split()[1].rsplit("-", 1)[0].split(":")[-1]
        require(releases, "No installed kernel module tree")
        for release in releases:
            module = output("modinfo", "-k", release, "-F", "version", "nvidia")
            require(module == version, f"NVIDIA module version mismatch for {release}; do not reboot")
    # Package and module verification is not boot validation.
    print("Kernel module trees verified. Boot entries/initramfs and actual boot remain to be checked.")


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


def boot_choice(layout, profile, plan, installed):
    import boot_compat
    chosen, reason = boot_compat.strategy(layout, profile, plan["kernels"], installed)
    if chosen == "limine":
        try:
            status = output("sudo", "bootctl", "status", "--no-pager")
        except subprocess.SubprocessError:
            return "preserve", "Cannot confirm EFI loader/Secure Boot state; preserve existing bootloader."
        import re
        if not re.search(r"(?m)^\s*Secure Boot:\s+disabled\b", status):
            chosen, reason = "preserve", "Secure Boot not confirmed disabled; preserve existing bootloader."
    return chosen, reason


def reconcile_boot(chosen, profile, plan, *, verify=False):
    import boot_compat
    if chosen == "limine":
        run(sys.executable, str(Path(__file__).with_name("limine.py")), "--profile", profile,
            "--verify" if verify else "--apply")
        if not verify:
            run(sys.executable, str(Path(__file__).with_name("limine.py")), "--profile", profile, "--verify")
    elif chosen == "grub":
        boot_compat.reconcile_grub(plan["kernels"], verify=verify)
        return "Existing GRUB menu retained/reconciled. Limine and Plymouth UKI migration deferred."
    else:
        return "Existing bootloader preserved; selected kernel boot entries and Plymouth boot integration not verified."
    return None


def packages_apply(plan, repos, add_cachy, add_multi):
    repositories.provision(add_cachy, add_multi)
    repos = configured_repos()
    repositories.check_order(repos)
    require(kernel_source_ready(plan, repos), "Kernel repository not ready")
    for repo in {target.split("/", 1)[0] for target in native_targets(plan, repos) if "/" in target}:
        repositories.check_signature_policy(repo)
    require(not plan["multilib"] or "multilib" in repos, "Multilib still unavailable")
    run("sudo", "pacman", "-Syu", "--needed", "--", *native_targets(plan, repos))
    verify_packages(plan["native"], [])
    verify_kernels(plan)
    install_aur(plan["aur"])
    verify_packages(plan["native"], plan["aur"])
    verify_kernels(plan)


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog="Shell wrapper also accepts --pull to fast-forward the checkout before applying.")
    parser.add_argument("--profile", choices=("vm", "desktop", "laptop"), help="Override automatic hardware detection")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--dry-run", action="store_true")
    modes.add_argument("--apply", action="store_true", help="Reconcile system (default when no mode is given)")
    modes.add_argument("--verify", action="store_true")
    parser.add_argument("--accept-candidate", action="store_true", help="Authorize the package/application plan")
    parser.add_argument("--confirm-boot", action="store_true", help="Confirm boot mounts and recovery backup reviewed")
    parser.add_argument("--enable-cachyos", action="store_true", help="Authorize the generic signed CachyOS repository")
    parser.add_argument("--enable-multilib", action="store_true", help="Authorize the stock multilib stanza")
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
        require(platform.freedesktop_os_release().get("ID") == "arch" and platform.machine() == "x86_64",
                "Plain x86_64 Arch required; other derivatives are not verified")
        require(apply or not (args.enable_cachyos or args.enable_multilib or args.replace_existing),
                "Repository and replacement options require apply")
        import boot_compat
        import deploy
        import system_reconcile
        virtual = is_vm()
        profile = args.profile or detect_profile(virtual)
        resolved = resolve(ROOT, profile)
        installed = installed_packages()
        plan = make_plan(resolved, gpu_devices(), virtual, installed, installed_kernels(installed))
        repos = configured_repos()
        repositories.check_order(repos)
        layout = boot_compat.inspect()
        plan.update(profile=profile, boot_layout=layout)
        plan["missing_native"] = sorted(name for name in set(plan["native"]) - installed
                                        if subprocess.run(["pacman", "-T", name], capture_output=True).returncode != 0)
        plan["missing_aur"] = sorted(set(plan["aur"]) - installed)
        plan["multilib_ready"] = not plan["multilib"] or "multilib" in repos
        plan["kernel_source_ready"] = kernel_source_ready(plan, repos)
        plan["graphical_login"] = "sddm" if "sddm" in plan["native"] else None
        print(json.dumps(plan, indent=2), flush=True)
        if args.dry_run:
            print("Read-only plan; bootloader compatibility is checked against recovery files before authorized apply.")
            return 0
        require(plan["kernels"], "Select kernels in linux/selections.toml")
        home = deploy.safe_live_home(profile)
        require(shutil.which("sudo"), "sudo required; configure admin privileges first")
        boot_preflight()
        if apply:
            require(confirm("Apply the selected system, packages, home configuration and login shell?", accepted=args.accept_candidate),
                    "Installation declined")
            require(confirm("Boot mounts checked; confirm a recovery backup/snapshot is available before full system upgrade",
                            accepted=args.confirm_boot), "Boot/recovery review declined")
            require(not plan["missing_aur"] or sys.stdin.isatty(), "AUR review requires interactive terminal")
            add_cachy = not plan["kernel_source_ready"]
            add_multi = not plan["multilib_ready"]
            if add_cachy:
                require(confirm("Add the signed generic CachyOS repository and trust its verified key?", accepted=args.enable_cachyos),
                        "CachyOS repository authorization declined")
            if add_multi:
                require(confirm("Enable stock Arch multilib?", accepted=args.enable_multilib), "Multilib authorization declined")
            require("linux-cachyos-rt-bore-lto" not in plan["kernels"] or
                    bool(set(repos) & {"cachyos-v3", "cachyos-v4"}),
                    "RT-Bore-LTO requires separate optimized repository and CPU review")
        else:
            require(plan["multilib_ready"] and plan["kernel_source_ready"], "Required repository not configured")
        chosen, reason = boot_choice(layout, profile, plan, installed)
        grub_before = output("pacman", "-Q", "grub") if chosen == "grub" and apply else None
        print("Boot policy:", reason, flush=True)
        if apply:
            # An already installed EFI hook cannot safely run in an incompatible
            # firmware/layout after a machine was switched from UEFI to BIOS.
            from limine import HOOK
            require(chosen == "limine" or not HOOK.exists(),
                    "Existing Limine pacman hook but incompatible boot layout; review before package upgrade")
            if not stage("Packages and kernel modules", lambda: packages_apply(plan, repos, add_cachy, add_multi)):
                return 1
        else:
            def verify_packages_and_kernels():
                verify_packages(plan["native"], plan["aur"])
                verify_kernels(plan)
            if not stage("Packages and kernel modules", verify_packages_and_kernels):
                return 1
        # Re-evaluate after package installation; boot files now exist.
        chosen, reason = boot_choice(layout, profile, plan, installed_packages())
        if chosen == "grub" and grub_before is not None and output("pacman", "-Q", "grub") != grub_before:
            # A new generator may emit syntax the installed GRUB core does not support.
            chosen, reason = "preserve", "GRUB package changed during upgrade; existing boot menu retained pending loader-version review."
        print("Boot policy:", reason, flush=True)
        # Boot validation is independent of home deployment; errors are
        # reported but do not prevent desktop repair. Publish committed themes
        # after home deployment, not stale preview/source data.
        home_ok = stage("Chezmoi deployment", lambda: deploy_home(home, profile, verify=args.verify, replace=args.replace_existing))
        if home_ok:
            if plan["graphical_login"] == "sddm":
                def graphical():
                    if args.verify:
                        run(sys.executable, str(Path(__file__).with_name("sddm_theme.py")), "--verify")
                        run(sys.executable, str(Path(__file__).with_name("sddm_display.py")), "--profile", profile, "--verify")
                        run("systemctl", "is-enabled", "sddm.service")
                        require(output("systemctl", "get-default") == "graphical.target", "Default target differs")
                    else:
                        run(sys.executable, str(Path(__file__).with_name("session_setup.py")), "--profile", profile, "--apply")
                        require(output("systemctl", "get-default") == "graphical.target", "Default target differs")
                        deploy.state_file(deploy.state_path(home) / "sddm-sync-error.txt").unlink(missing_ok=True)
                stage("Graphical login", graphical)
            stage("Login shell", lambda: system_reconcile.login_shell(resolved, verify=args.verify))
            stage("Mise runtime configuration", lambda: system_reconcile.mise(resolved, home, verify=args.verify))
        else:
            results.append(("Graphical login, shell and Mise", "SKIPPED: home deployment failed"))
        if chosen == "limine" and not home_ok:
            results.append(("Boot loader and Plymouth", "SKIPPED: committed appearance unavailable"))
        else:
            boot_ok = stage("Boot loader and Plymouth", lambda: reconcile_boot(chosen, profile, plan, verify=args.verify))
            if boot_ok and chosen == "limine" and not args.verify:
                deploy.state_file(deploy.state_path(home) / "limine-sync-error.txt").unlink(missing_ok=True)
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
            print("No automatic reboot or firmware mode change. Review deferred/failed boot items before rebooting.", flush=True)


if __name__ == "__main__":
    sys.exit(main())
