"""Stage 3 Arch package installer; explicit apply only, no live desktop deployment."""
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
    return set(output("pacman-conf", "--repo-list").splitlines())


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
    missing = (set(native) | set(aur)) - installed_packages()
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
    args = parser.parse_args()
    try:
        require(os.geteuid() != 0, "Run as your normal user, not root")
        require(platform.freedesktop_os_release().get("ID") == "arch" and platform.machine() == "x86_64",
                "Stage 3 supports plain x86_64 Arch only; other derivatives are not verified")
        resolved = resolve(ROOT, args.profile)
        installed = installed_packages()
        plan = make_plan(resolved, gpu_devices(), is_vm(), installed, installed_kernels(installed))
        repos = configured_repos()
        plan["missing_native"] = sorted(set(plan["native"]) - installed)
        plan["missing_aur"] = sorted(set(plan["aur"]) - installed)
        plan["multilib_ready"] = not plan["multilib"] or "multilib" in repos
        plan["kernel_source_ready"] = (not (set(plan["kernels"]) & CACHY_KERNELS)
                                       or bool(repos & {"cachyos", "cachyos-v3", "cachyos-v4", "cachyos-znver4"}))
        if "linux-cachyos-rt-bore-lto" in plan["kernels"]:
            plan["kernel_source_ready"] = bool(repos & {"cachyos-v3", "cachyos-v4"})
        plan["repository_setup"] = ("configured; package availability not verified until transaction"
                                    if plan["kernel_source_ready"] else "CachyOS repository required; review kernel-only provisioning before apply")
        print(json.dumps(plan, indent=2), flush=True)
        print("Full native transaction:", shlex.join(["sudo", "pacman", "-Syu", "--needed", "--", *plan["native"]]))
        if not args.apply and not args.verify:
            if not plan["kernels"]:
                print("Kernel selection unset; apply blocked until selected in linux/selections.toml.")
            return 0
        require(plan["kernels"], "Select kernels in linux/selections.toml before apply/verify")
        require(plan["multilib_ready"], "Multilib required but disabled; review and enable its stanza manually")
        require(plan["kernel_source_ready"], "CachyOS signed repository not configured; see linux/README.md")
        if args.verify:
            verify_packages(plan["native"], plan["aur"])
            verify_kernels(plan)
            return 0
        require(args.accept_candidate and args.confirm_boot,
                "Apply requires --accept-candidate and --confirm-boot after reviewing plan and snapshot")
        require(shutil.which("sudo"), "sudo required; configure admin privileges first")
        require(not plan["missing_aur"] or sys.stdin.isatty(), "AUR review requires interactive terminal")
        boot_preflight()
        # No partial upgrades or no-confirm, no forced overwrite, no package removal.
        run("sudo", "pacman", "-Syu", "--needed", "--", *plan["native"])
        verify_packages(plan["native"], [])
        verify_kernels(plan)
        install_aur(plan["aur"])
        verify_packages(plan["native"], plan["aur"])
        verify_kernels(plan)
        print("Package verification passed. No services, dotfiles or bootloader were configured.")
        return 0
    except (ValueError, OSError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as exc:
        print(f"Installation error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
