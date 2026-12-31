"""Arch package and graphical login installer; explicit apply only, no live session restart."""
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
        if name in installed_packages():
            continue
        with tempfile.TemporaryDirectory(prefix="configs-aur-") as temp:
            source = Path(temp) / name
            run("git", "clone", "--", f"https://aur.archlinux.org/{name}.git", str(source))
            print(f"Review every build file in {source} (including PKGBUILD and install scripts).")
            require(input(f"Build {name} as your normal user? [y/N] ").strip().lower() == "y",
                    f"AUR build declined for {name}; re-run to resume")
            run("makepkg", "--syncdeps", "--install", "--needed", cwd=source)
        verify_packages([], [name])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", required=True)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--dry-run", action="store_true")
    modes.add_argument("--apply", action="store_true")
    modes.add_argument("--verify", action="store_true")
    parser.add_argument("--accept-candidate", action="store_true",
                        help="Explicitly authorize historical candidate package list")
    parser.add_argument("--confirm-boot", action="store_true",
                        help="Confirm boot mounts and recovery snapshot reviewed")
    parser.add_argument("--enable-cachyos", action="store_true",
                        help="Explicitly authorize adding generic signed CachyOS repository and trusting its signing key")
    parser.add_argument("--enable-multilib", action="store_true",
                        help="Explicitly authorize enabling the stock multilib stanza")
    args = parser.parse_args()
    try:
        require(os.geteuid() != 0, "Run as your normal user, not root")
        require(platform.freedesktop_os_release().get("ID") == "arch" and platform.machine() == "x86_64",
                "Stage 3 supports plain x86_64 Arch only; other derivatives are not verified")
        resolved = resolve(ROOT, args.profile)
        installed = installed_packages()
        plan = make_plan(resolved, gpu_devices(), is_vm(), installed, installed_kernels(installed))
        repos = configured_repos()
        repositories.check_order(repos)
        require(not (args.enable_cachyos or args.enable_multilib) or args.apply,
                "Repository changes require --apply")
        plan["missing_native"] = sorted(name for name in set(plan["native"]) - installed
                                        if subprocess.run(["pacman", "-T", name], capture_output=True).returncode != 0)
        plan["missing_aur"] = sorted(set(plan["aur"]) - installed)
        plan["multilib_ready"] = not plan["multilib"] or "multilib" in repos
        plan["kernel_source_ready"] = kernel_source_ready(plan, repos)
        plan["repository_setup"] = ("configured; package availability not verified until transaction"
                                    if plan["kernel_source_ready"] else "CachyOS repository required; --enable-cachyos authorizes generic repository")
        plan["graphical_login"] = "sddm" if "sddm" in plan["native"] else None
        print(json.dumps(plan, indent=2), flush=True)
        if "linux-cachyos-rt-bore-lto" not in plan["kernels"] or plan["kernel_source_ready"]:
            print("Full native transaction:", shlex.join(["sudo", "pacman", "-Syu", "--needed", "--", *native_targets(plan, repos)]))
        if not args.apply and not args.verify:
            if not plan["kernels"]:
                print("Kernel selection unset; apply blocked until selected in linux/selections.toml.")
            return 0
        require(plan["kernels"], "Select kernels in linux/selections.toml before apply/verify")
        if args.verify:
            require(plan["multilib_ready"] and plan["kernel_source_ready"], "Required repository not configured")
            verify_packages(plan["native"], plan["aur"])
            verify_kernels(plan)
            if plan["graphical_login"] == "sddm":
                run(sys.executable, str(Path(__file__).with_name("sddm_theme.py")), "--verify")
                run(sys.executable, str(Path(__file__).with_name("sddm_display.py")), "--profile", args.profile, "--verify")
            if args.profile == "vm":
                run(sys.executable, str(Path(__file__).with_name("limine.py")), "--profile", args.profile, "--verify")
            return 0
        require(args.accept_candidate and args.confirm_boot,
                "Apply requires --accept-candidate and --confirm-boot after reviewing plan and snapshot")
        require(shutil.which("sudo"), "sudo required; configure admin privileges first")
        require(not plan["missing_aur"] or sys.stdin.isatty(), "AUR review requires interactive terminal")
        boot_preflight()
        add_cachy = not plan["kernel_source_ready"] and args.enable_cachyos
        add_multi = not plan["multilib_ready"] and args.enable_multilib
        require(plan["kernel_source_ready"] or add_cachy,
                "CachyOS repository required; review plan and rerun with --enable-cachyos")
        require(plan["multilib_ready"] or add_multi,
                "Multilib required; review plan and rerun with --enable-multilib")
        require("linux-cachyos-rt-bore-lto" not in plan["kernels"] or
                bool(set(repos) & {"cachyos-v3", "cachyos-v4"}),
                "RT-Bore-LTO requires separate optimized repository and CPU review")
        repositories.provision(add_cachy, add_multi)
        repos = configured_repos()
        repositories.check_order(repos)
        require(kernel_source_ready(plan, repos), "Kernel repository not ready")
        for repo in {target.split("/", 1)[0] for target in native_targets(plan, repos) if "/" in target}:
            repositories.check_signature_policy(repo)
        require(not plan["multilib"] or "multilib" in repos, "Multilib still unavailable")
        # No partial upgrades or no-confirm, no forced overwrite, no package removal.
        run("sudo", "pacman", "-Syu", "--needed", "--", *native_targets(plan, repos))
        verify_packages(plan["native"], [])
        verify_kernels(plan)
        install_aur(plan["aur"])
        verify_packages(plan["native"], plan["aur"])
        verify_kernels(plan)
        if plan["graphical_login"] == "sddm":
            run(sys.executable, str(Path(__file__).with_name("session_setup.py")), "--profile", args.profile, "--apply")
        if args.profile == "vm":
            run(sys.executable, str(Path(__file__).with_name("limine.py")), "--profile", args.profile, "--apply")
        print("Package verification passed. Graphical login and VM Limine entry provisioned; no default bootloader change or session restart.")
        return 0
    except (ValueError, OSError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as exc:
        print(f"Installation error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
