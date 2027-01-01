"""Add persistent CachyOS UKIs alongside an existing Arch recovery UKI."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys

from resolve import ROOT, require, resolve
from install import installed_packages, installed_kernels, is_vm

KERNELS = {"linux-cachyos", "linux-cachyos-lts", "linux-cachyos-rt-bore", "linux-cachyos-rt-bore-lto"}
ESP = Path("/boot")
PRESETS = Path("/etc/mkinitcpio.d")
ORIGINAL = ESP / "EFI/Linux/arch-linux.efi"
CMDLINE = Path("/etc/kernel/cmdline")
PLYMOUTH_CONFIG = Path("/etc/mkinitcpio-configs-plymouth.conf")
PLYMOUTH_CMDLINE = Path("/etc/kernel/cmdline-configs-plymouth")
MARKER = "# configs: managed default UKI; existing Arch preset is untouched."


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def output(*args):
    return run(*args, capture_output=True, text=True).stdout.strip()


def root_read(path):
    return run("sudo", "cat", str(path), capture_output=True, text=True).stdout


def root_exists(path):
    return subprocess.run(["sudo", "test", "-e", str(path)], check=False).returncode == 0


def root_regular(path):
    require(subprocess.run(["sudo", "test", "-f", str(path)]).returncode == 0 and
            subprocess.run(["sudo", "test", "!", "-L", str(path)]).returncode == 0,
            f"Missing or nonregular file: {path}")


def uki_path(kernel):
    require(kernel in KERNELS, f"Unsupported extra UKI kernel: {kernel}")
    return ESP / "EFI/Linux" / ("configs-" + kernel + ".efi")


def transform_preset(kernel, text):
    """Only accept the single-default package preset layout observed on the VM."""
    target = uki_path(kernel)
    require("\r" not in text, "Unexpected preset line endings")
    active = {}
    for line in text.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        m = re.fullmatch(r"([A-Za-z_][A-Za-z0-9_]*)=(.*)", s)
        require(m is not None, f"Unrecognized preset line: {s}")
        key, value = m.groups()
        require(key not in active, f"Duplicate preset field: {key}")
        require(key in {"ALL_kver", "ALL_config", "PRESETS", "default_image",
                        "default_uki", "default_cmdline", "default_config"},
                f"Custom preset field {key}; review manually")
        active[key] = value
    require(active.get("ALL_kver") in {f'"/boot/vmlinuz-{kernel}"', f"'/boot/vmlinuz-{kernel}'"},
            "Unexpected kernel image location")
    require(active.get("PRESETS") in {"('default')", '("default")'}, "Not a single-default preset")
    for key in ("ALL_config", "default_config"):
        if key in active:
            require(active[key] in {'"/etc/mkinitcpio.conf"', "'/etc/mkinitcpio.conf'", f'"{PLYMOUTH_CONFIG}"'},
                    "Custom initramfs config; review manually")
    expected = f'"{target}"'
    if "default_uki" in active:
        require(active["default_uki"] == expected and MARKER in text and "default_image" not in active and
                active.get("default_cmdline") in {f'"{CMDLINE}"', f'"{PLYMOUTH_CMDLINE}"'},
                "Existing UKI preset not owned by configs; do not overwrite")
        return text
    require(active.get("default_image") in {f'"/boot/initramfs-{kernel}.img"', f"'/boot/initramfs-{kernel}.img'"},
            "Unexpected default initramfs target")
    require("default_cmdline" not in active, "Custom preset command line; review manually")
    lines = [("# " + line if line.strip().startswith("default_image=") else line)
             for line in text.splitlines()]
    return "\n".join(lines) + f"\n\n{MARKER}\ndefault_uki={expected}\ndefault_cmdline=\"{CMDLINE}\"\n"


def verify_uki(path):
    root_regular(path)
    require(subprocess.run(["sudo", "test", "-s", str(path)]).returncode == 0,
            f"Empty UKI: {path}")
    # UKIs must contain the kernel, initramfs and embedded command line.
    sections = output("sudo", "objdump", "-h", str(path))
    for section in (".linux", ".initrd", ".cmdline"):
        require(re.search(r"(?m)^\s*\d+\s+" + re.escape(section) + r"\s", sections),
                f"{path}: missing section {section}")
    output("sudo", "bootctl", "kernel-inspect", str(path))
    print(f"UKI inspected: {path.name}")


def replace_preset(path, candidate, original_text):
    """Preserve root metadata and backup before atomic preset replacement."""
    require(root_read(path) == original_text, f"Preset changed concurrently: {path}")
    backup = output("sudo", "mktemp", str(path) + ".configs-backup.XXXXXXXX")
    run("sudo", "cp", "--preserve=all", "--", str(path), backup)
    staging = output("sudo", "mktemp", str(PRESETS / ".configs-preset.XXXXXXXX"))
    try:
        run("sudo", "cp", "--preserve=all", "--", str(path), staging)
        run("sudo", "tee", staging, input=candidate.encode(), stdout=subprocess.DEVNULL)
        require(root_read(path) == original_text, f"Preset changed concurrently: {path}")
        run("sudo", "mv", "-T", "--", staging, str(path))
    finally:
        run("sudo", "rm", "-f", "--", staging)
    print(f"Preset backup: {backup}", flush=True)
    return backup


def preflight(profile):
    require(profile in ("vm", "desktop", "laptop") and (profile == "vm") == is_vm(),
            "Boot profile must match detected virtualization")
    require(Path("/sys/firmware/efi").is_dir(), "UEFI required; preserve legacy bootloader")
    require(os.geteuid() != 0, "Run as user with sudo, not root")
    require(output("sudo", "bootctl", "--print-esp-path") == str(ESP), "ESP is not /boot; review manually")
    require(output("findmnt", "--mountpoint", str(ESP), "--noheadings", "--output", "TARGET") == str(ESP),
            "ESP is not mounted at /boot")
    status = output("sudo", "bootctl", "status", "--no-pager")
    require(re.search(r"(?m)^\s*Secure Boot:\s+disabled\b", status),
            "Secure Boot not confirmed disabled; signing policy must be reviewed")
    root_regular(ORIGINAL)
    root_regular(CMDLINE)
    cmdline = root_read(CMDLINE).strip()
    require(cmdline and "root=" in cmdline and "initrd=" not in cmdline,
            "Expected existing root command line without external initrd")
    # Preserve actual machine root parameters verbatim; don't reconstruct PARTUUID.
    original_hash = output("sudo", "sha256sum", str(ORIGINAL)).split()[0]
    plan = resolve(ROOT, profile)
    kernels = [k for k in plan["system"]["kernels"] if k in KERNELS]
    require(kernels, "No selected CachyOS kernels")
    require(set(kernels) <= set(installed_kernels(installed_packages()).values()),
            "Selected kernel module trees missing")
    files = []
    for kernel in kernels:
        preset = PRESETS / (kernel + ".preset")
        root_regular(preset)
        root_regular(ESP / ("vmlinuz-" + kernel))
        original = root_read(preset)
        candidate = transform_preset(kernel, original)
        target = uki_path(kernel)
        exists = root_exists(target)
        require(not exists or candidate == original, f"Refusing to overwrite unowned UKI: {target}")
        files.append((kernel, preset, original, candidate, target, exists))
    free = int(output("sudo", "df", "-B1", "--output=avail", str(ESP)).splitlines()[-1].strip())
    original_size = int(output("sudo", "stat", "-c", "%s", str(ORIGINAL)))
    needed = sum(not exists for _, _, _, _, _, exists in files)
    # Conservative estimate, not a guarantee; original UKI size is a reference.
    if needed:
        require(free >= needed * (2 * original_size + 64 * 1024**2),
                "Insufficient conservative ESP free-space headroom")
    return files, original_hash, free


def configure(profile, action):
    files, original_hash, free = preflight(profile)
    print(f"ESP free: {free // (1024**2)} MiB; original Arch UKI retained")
    for kernel, preset, original, candidate, target, exists in files:
        print(f"{kernel}: {target} ({'existing' if exists else 'create'})")
    if action == "dry-run":
        return
    if action == "verify":
        for _, _, original, candidate, target, _ in files:
            require(original == candidate, "Persistent UKI preset not configured")
            verify_uki(target)
    else:
        for kernel, preset, original, candidate, target, exists in files:
            if exists:
                verify_uki(target)
                continue
            backup = None
            started = False
            try:
                if candidate != original:
                    backup = replace_preset(preset, candidate, original)
                require(not root_exists(target), f"Target appeared concurrently: {target}")
                started = True
                run("sudo", "mkinitcpio", "-p", kernel)
                verify_uki(target)
            except BaseException:
                # On failure, remove only the new managed name; restore preset if changed.
                # The existing Arch UKI is never targeted.
                if started:
                    run("sudo", "rm", "-f", "--", str(target))
                if backup is not None:
                    run("sudo", "cp", "--preserve=all", "--", backup, str(preset))
                raise
    require(output("sudo", "sha256sum", str(ORIGINAL)).split()[0] == original_hash,
            "Original Arch UKI changed unexpectedly; review before reboot")
    entries = output("sudo", "bootctl", "list", "--no-pager")
    for _, _, _, _, target, _ in files:
        require(re.search(r"(?m)^\s*id:\s+" + re.escape(target.name) + r"\s*$", entries),
                f"Boot entry missing: {target.name}")
    require(re.search(r"(?m)^\s*id:\s+arch-linux\.efi\s*$", entries), "Original Arch boot entry missing")
    print("Verified boot entries:", ", ".join([ORIGINAL.name] + [f[4].name for f in files]))
    print("UKI files and systemd-boot entries verified. Actual boot and default selection are not changed/tested.")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--profile", required=True)
    choices = p.add_mutually_exclusive_group()
    choices.add_argument("--dry-run", action="store_true")
    choices.add_argument("--apply", action="store_true")
    choices.add_argument("--verify", action="store_true")
    args = p.parse_args()
    try:
        configure(args.profile, "apply" if args.apply else "verify" if args.verify else "dry-run")
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        print(f"Boot configuration failed: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
