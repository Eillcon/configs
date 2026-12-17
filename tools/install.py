"""Install the selected Arch desktop packages as a normal user."""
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

from deploy import xdg
from resolve import ROOT, name, resolve

# NVIDIA's supported GPU list identifies both RTX 4060 Ti PCI device IDs.
RTX_4060_TI = {"0x2803", "0x2805"}
STOCK_NVIDIA = {"linux": "nvidia-open", "linux-lts": "nvidia-open-lts"}
DKMS_KERNELS = {*STOCK_NVIDIA, "linux-cachyos", "linux-cachyos-lts"}


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def output(*args):
    return run(*args, capture_output=True, text=True).stdout.strip()


def installed_packages():
    return set(output("pacman", "-Qq").splitlines())


def configured_repos(config=None):
    args = ["pacman-conf"]
    if config is not None:
        args += ["--config", str(config)]
    return set(output(*args, "--repo-list").splitlines())


def gpu_devices(root=Path("/sys/bus/pci/devices")):
    devices = set()
    for path in root.iterdir():
        if (path / "class").read_text().strip().startswith("0x03"):
            devices.add(((path / "vendor").read_text().strip().lower(),
                         (path / "device").read_text().strip().lower()))
    return devices


def kernel_releases(installed, root=Path("/usr/lib/modules")):
    """Return module trees belonging to installed kernel packages."""
    result = {}
    for path in sorted(root.glob("*/pkgbase")):
        base = name(path.read_text().strip(), "kernel package")
        if base in installed:
            result[path.parent.name] = base
    return result


def nvidia_version(release):
    return output("modinfo", "-k", release, "-F", "version", "nvidia")


def nvidia_plan(kernels, installed, native, driver_version):
    """Preserve an existing driver family or choose an open module for known hardware."""
    if not kernels:
        raise ValueError("No installed kernel module tree found; check the kernel and reboot if recently upgraded")
    chosen = set()
    if "nvidia-open-dkms" in installed:
        chosen.add("nvidia-open-dkms")
    elif any(p in installed for p in ("nvidia-dkms", "nvidia", "nvidia-lts")):
        raise ValueError("Existing proprietary NVIDIA driver detected; review its compatibility before switching to the open driver")
    elif any(base not in STOCK_NVIDIA for base in kernels.values()):
        # Preserve installed modules on custom kernels (e.g. CachyOS packages).
        try:
            if driver_version and all(nvidia_version(release) == driver_version for release in kernels):
                return chosen
        except subprocess.CalledProcessError:
            pass
        if any(p in installed for p in STOCK_NVIDIA.values()):
            raise ValueError("Existing stock NVIDIA modules with a custom kernel; review the module strategy first")
        chosen.add("nvidia-open-dkms")
    else:
        chosen.update(STOCK_NVIDIA[base] for base in kernels.values())
    if "nvidia-open-dkms" in chosen:
        for base in set(kernels.values()):
            header = base + "-headers"
            if base not in DKMS_KERNELS and header not in installed | native:
                raise ValueError(f"Custom kernel {base}: add matching headers to the hardware package list first")
            chosen.add(header)
    return chosen


def needs_multilib(packages):
    return "steam" in packages or any(p.startswith("lib32-") for p in packages)


def graphics_plan(plan, devices, kernels, installed, driver_version=None):
    native = set(plan["packages"]["native"])
    profile = plan["profile"]
    vendors = {vendor for vendor, _ in devices}
    if profile == "vm":
        # Explicit VM packages avoid accidentally choosing a physical Vulkan provider.
        if "nvidia-utils" in native:
            raise ValueError("VM profile requests physical NVIDIA drivers")
        return native
    if not devices:
        raise ValueError("No PCI graphics device detected; review the device profile")
    if "nvidia-utils" in native and "0x10de" not in vendors:
        raise ValueError("NVIDIA packages selected but no NVIDIA graphics device detected")
    multilib = needs_multilib(native)
    if "0x10de" in vendors:
        ids = {device for vendor, device in devices if vendor == "0x10de"}
        if not ids <= RTX_4060_TI:
            raise ValueError("Unconfigured NVIDIA GPU: " + ", ".join(sorted(ids)) +
                             ". Confirm the model and compatible driver before adding support")
        native.add("nvidia-utils")
        if multilib:
            native.add("lib32-nvidia-utils")
        native.update(nvidia_plan(kernels, installed, native, driver_version))
    for vendor, driver in (("0x8086", "vulkan-intel"), ("0x1002", "vulkan-radeon")):
        if vendor in vendors:
            native.update(("mesa", driver))
            if multilib:
                native.update(("lib32-mesa", "lib32-" + driver))
    if not vendors & {"0x10de", "0x8086", "0x1002"}:
        raise ValueError("Unknown graphics vendor; select a matching hardware profile (vm for a virtual machine)")
    return native


def multilib_config(text):
    """Enable only Arch's standard commented multilib stanza."""
    lines = text.splitlines(keepends=True)
    matches = [i for i, line in enumerate(lines) if line.strip() == "#[multilib]"]
    if len(matches) != 1:
        raise ValueError("Custom pacman.conf: enable [multilib] manually and retry")
    i = matches[0]
    if i + 1 >= len(lines) or lines[i + 1].strip() != "#Include = /etc/pacman.d/mirrorlist":
        raise ValueError("Custom multilib stanza: enable it manually and retry")
    lines[i] = lines[i].replace("#", "", 1)
    lines[i + 1] = lines[i + 1].replace("#", "", 1)
    return "".join(lines)


def enable_multilib():
    path = Path("/etc/pacman.conf")
    with tempfile.TemporaryDirectory(prefix="desktop-pacman-") as directory:
        candidate = Path(directory) / "pacman.conf"
        candidate.write_text(multilib_config(path.read_text()))
        if configured_repos(config=candidate) != configured_repos() | {"multilib"}:
            raise ValueError("Candidate configuration changes unexpected repositories")
        # The explicit flag authorizes the edit; install preserves a numbered backup.
        run("sudo", "install", "--backup=numbered", "--mode=0644", str(candidate), str(path))
    if "multilib" not in configured_repos():
        raise ValueError("Multilib is still disabled")


def verify_packages(native, aur):
    missing = (native | aur) - installed_packages()
    if missing:
        raise ValueError("Missing packages: " + ", ".join(sorted(missing)))


def verify_nvidia(native):
    if "nvidia-utils" not in native:
        return
    installed = installed_packages()
    version = output("pacman", "-Q", "nvidia-utils").split()[1]
    upstream = version.rsplit("-", 1)[0].split(":")[-1]
    kernels = kernel_releases(installed)
    if not kernels:
        raise ValueError("Cannot verify NVIDIA module: no installed kernel module tree")
    for release in kernels:
        try:
            module = nvidia_version(release)
        except subprocess.CalledProcessError as exc:
            raise ValueError(f"NVIDIA module missing for {release}; resolve before rebooting") from exc
        if module != upstream:
            raise ValueError(f"NVIDIA module {module} does not match userspace {upstream} for {release}; resolve before rebooting")


def install_aur(packages):
    """Build each missing package as the user, after reviewing its source."""
    for package in sorted(packages):
        if package in installed_packages():
            continue
        name(package, "AUR package")
        with tempfile.TemporaryDirectory(prefix="desktop-aur-") as directory:
            source = Path(directory) / package
            run("git", "clone", "--", f"https://aur.archlinux.org/{package}.git", str(source))
            print(f"\nReview {package}'s PKGBUILD and all accompanying files in {source}.", flush=True)
            print("Open another terminal to inspect the files; this build directory is temporary.", flush=True)
            if input(f"Build and install {package} after review? [y/N] ").strip().lower() != "y":
                raise ValueError(f"AUR build declined for {package}; retry when ready")
            run("makepkg", "--syncdeps", "--install", "--needed", cwd=source)
        if package not in installed_packages():
            raise ValueError(f"AUR build did not install {package}")


def saved_profile():
    config = xdg("XDG_CONFIG_HOME", ".config") / "chezmoi/personal-desktop.json"
    if not config.is_file():
        raise ValueError("Choose --profile desktop, laptop or vm")
    return json.loads(config.read_text())["data"]["profile"]


def print_plan(profile, native, aur, installed, multilib_missing, helper):
    print(f"Profile: {profile}")
    print("Missing native packages:", " ".join(sorted(native - installed)) or "(none)")
    print("Missing AUR packages:", " ".join(sorted(aur - installed)) or "(none)")
    print(f"Already installed: {len((native | aur) & installed)}")
    print("Multilib:", "must be enabled" if multilib_missing else "ready or not required")
    if native - installed:
        print("Native transaction:", shlex.join(["sudo", "pacman", "-Syu", "--needed", "--", *sorted(native - installed)]))
    if aur - installed:
        print("AUR route:", helper if helper else "reviewed git clone + makepkg")
    sys.stdout.flush()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", help="Hardware profile (defaults to the saved profile)")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--dry-run", action="store_true", help="Preview only (default)")
    modes.add_argument("--apply", action="store_true", help="Install and deploy selected configuration")
    modes.add_argument("--verify", action="store_true", help="Check package presence and NVIDIA modules")
    parser.add_argument("--enable-multilib", action="store_true", help="Allow enabling the stock multilib stanza with a backup")
    parser.add_argument("--aur-helper", choices=["paru", "yay"], help="Use an already-installed helper instead of manual builds")
    parser.add_argument("--packages-only", action="store_true", help="Skip Chezmoi deployment on apply")
    args = parser.parse_args()
    try:
        if os.geteuid() == 0:
            raise ValueError("Run as the desktop user without sudo")
        os_id = platform.freedesktop_os_release().get("ID")
        if os_id not in {"arch", "cachyos"} or platform.machine() != "x86_64":
            raise ValueError("This package installer supports x86_64 Arch Linux and CachyOS")
        profile = args.profile if args.profile is not None else saved_profile()
        plan = resolve(ROOT, profile)
        installed = installed_packages()
        driver_version = None
        if "nvidia-utils" in installed:
            driver_version = output("pacman", "-Q", "nvidia-utils").split()[1].rsplit("-", 1)[0].split(":")[-1]
        native = graphics_plan(plan, gpu_devices(), kernel_releases(installed), installed, driver_version)
        aur = set(plan["packages"]["aur"])
        if aur - installed:
            native.add("base-devel")
        if native & aur:
            raise ValueError("Native and AUR package sources overlap")
        multilib_missing = needs_multilib(native) and "multilib" not in configured_repos()
        print_plan(profile, native, aur, installed, multilib_missing, args.aur_helper)
        if args.verify:
            if multilib_missing:
                raise ValueError("Multilib is required but not enabled")
            verify_packages(native, aur)
            verify_nvidia(native)
            print("Package verification passed.")
            return 0
        if not args.apply:
            return 0
        if args.aur_helper and aur - installed and not shutil.which(args.aur_helper):
            raise ValueError(f"Requested AUR helper {args.aur_helper} is not installed")
        if aur - installed and not args.aur_helper and not sys.stdin.isatty():
            raise ValueError("Manual AUR review requires an interactive terminal")
        if multilib_missing:
            if not args.enable_multilib:
                raise ValueError("Multilib is required; rerun with --enable-multilib or enable it manually")
            enable_multilib()
        missing = native - installed
        if missing or aur - installed or multilib_missing:
            # Refresh and upgrade in the same transaction, including before AUR builds.
            run("sudo", "pacman", "-Syu", "--needed", *(["--", *sorted(missing)] if missing else []))
        verify_packages(native, set())
        verify_nvidia(native)
        missing_aur = aur - installed_packages()
        if missing_aur:
            if args.aur_helper:
                run(args.aur_helper, "-S", "--needed", "--", *sorted(missing_aur))
            else:
                install_aur(missing_aur)
        verify_packages(native, aur)
        if not args.packages_only:
            run(sys.executable, str(ROOT / "tools/deploy.py"), "--profile", profile, "--apply")
        print("Selected packages installed and verified.")
        return 0
    except (ValueError, KeyError, OSError, TypeError, IndexError, EOFError, subprocess.CalledProcessError) as exc:
        print(f"Installation error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
