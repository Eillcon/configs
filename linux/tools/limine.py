"""User-side installer and committed appearance adapter for the Limine manager."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from resolve import ROOT, require, resolve
from sddm_theme import committed_appearance, sudo
from limine_system import BASE, HELPER, validate_theme

HOOK = Path("/etc/pacman.d/hooks/99-configs-limine.hook")
HOOK_DATA = b"""# configs: refresh the packaged EFI executable and fixed UKI paths after mkinitcpio
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = limine
Target = linux-cachyos
Target = linux-cachyos-lts
Target = mkinitcpio
Target = systemd

[Action]
Description = Synchronising configs Limine boot menu
When = PostTransaction
Exec = /usr/local/lib/configs-limine/manage refresh
"""
SOURCE = ROOT / "linux/tools/limine_system.py"

def request(root, home):
    appearance, wallpaper = committed_appearance(root, home)
    return validate_theme({**{key: appearance["colors"][key] for key in ("background", "text", "accent")},
                           "wallpaper": hashlib.sha256(wallpaper).hexdigest()})

def catalog(root):
    from appearance.generate import wallpapers
    return {"wallpaper-" + hashlib.sha256(data).hexdigest() + ".jpg": data
            for data in wallpapers(root).values()}

def ready(root):
    try:
        return (HELPER.read_bytes() == (root / "linux/tools/limine_system.py").read_bytes()
                and HOOK.read_bytes() == HOOK_DATA
                and all((BASE / name).is_file() for name in catalog(root)))
    except OSError:
        return False

def provision(root, home, initial=False):
    require(os.geteuid() != 0, "Run as normal user")
    require(shutil.which("magick"), "ImageMagick required; run installer")
    uid = os.getuid()
    from limine_system import trusted
    for folder in (BASE, HOOK.parent):
        if not folder.exists() and not folder.is_symlink():
            sudo("install", "-d", "-o", "root", "-g", "root", "-m", "0755", folder)
        trusted(folder, True)
    if HOOK.exists() or HOOK.is_symlink():
        trusted(HOOK)
        require(HOOK.read_bytes().startswith(b"# configs:"), "Unowned pacman hook; review manually")
    with tempfile.TemporaryDirectory(prefix="configs-limine-install-") as temp:
        folder = Path(temp)
        def install(name, data, target, mode="0644"):
            source = folder / name
            source.write_bytes(data)
            stage = target.with_name("." + target.name + ".configs-new")
            sudo("install", "-o", "root", "-g", "root", "-m", mode, source, stage)
            sudo("mv", "-T", "--", stage, target)
        # Conversion runs as the normal user, not in the passwordless helper.
        for name, data in catalog(root).items():
            source = folder / "input.webp"
            source.write_bytes(data)
            output = folder / name
            subprocess.run(["magick", str(source), "-resize", "1920x1080>", "-strip",
                            "-quality", "85", str(output)], check=True)
            require(output.stat().st_size <= 8*1024**2, "Converted wallpaper too large")
            install(name, output.read_bytes(), BASE / name)
        install("manage", (root / "linux/tools/limine_system.py").read_bytes(), HELPER, "0755")
        if initial:
            install("theme.json", json.dumps(request(root, home)).encode(), BASE / "theme.json")
            sudo(HELPER, "install")
        else:
            sudo(HELPER, "refresh")
        install("hook", HOOK_DATA, HOOK)
        rule = folder / "sudoers"
        rule.write_text(f"# configs: restricted Limine appearance only\n#{uid} ALL=(root) NOPASSWD: NOSETENV: {HELPER} theme\n")
        target = Path(f"/etc/sudoers.d/90-configs-limine-{uid}")
        stage = target.with_name("." + target.name + ".configs-new")
        sudo("install", "-o", "root", "-g", "root", "-m", "0440", rule, stage)
        try:
            sudo("visudo", "-cf", stage)
            sudo("mv", "-T", "--", stage, target)
        finally:
            sudo("rm", "-f", "--", stage)

def sync_committed(root, home, *, provision_updates=False):
    # No implicit bootloader installation through cpull or appearance settings.
    if not HELPER.is_file():
        return
    if provision_updates and not ready(root):
        provision(root, home)
    require(ready(root), "Limine helper/catalog outdated; run linux/limine.sh --apply")
    data = request(root, home)
    subprocess.run(["sudo", "-n", "--", str(HELPER), "theme"], input=json.dumps(data).encode(),
                   check=True, timeout=30, stdout=subprocess.DEVNULL)
    print("Limine committed appearance synchronised.", file=sys.stderr)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--profile", default="vm")
    mode = p.add_mutually_exclusive_group()
    for flag in ("dry-run", "apply", "verify", "try-next", "activate", "rollback", "snapshot"):
        mode.add_argument("--" + flag, action="store_true")
    mode.add_argument("--delete-snapshot", metavar="ID")
    args = p.parse_args()
    try:
        require(os.geteuid() != 0, "Run as normal user")
        require(args.profile in ("vm", "laptop", "desktop"), "Unknown hardware profile")
        from boot import configure
        from install import is_vm
        require((args.profile == "vm") == is_vm(), "Profile must match detected virtualization")
        require(Path("/sys/firmware/efi").is_dir(), "Legacy BIOS: EFI Limine is not configured; preserve existing bootloader")
        require(tuple(resolve(ROOT, args.profile)["system"]["kernels"]) == ("linux-cachyos", "linux-cachyos-lts"),
                "Selected kernel order must match Limine policy")
        if args.apply:
            subprocess.run(["pacman", "-Q", "limine", "efibootmgr", "btrfs-progs", "imagemagick", "binutils"], check=True)
            configure(args.profile, "apply")
            # Existing Plymouth migration is persistent; do not rebuild on every install.
            from boot import PLYMOUTH_CMDLINE, PLYMOUTH_CONFIG, PRESETS, root_read
            for kernel in ("linux-cachyos", "linux-cachyos-lts"):
                preset = root_read(PRESETS / (kernel + ".preset"))
                if str(PLYMOUTH_CMDLINE) not in preset or str(PLYMOUTH_CONFIG) not in preset:
                    subprocess.run([sys.executable, str(ROOT / "linux/tools/plymouth_setup.py"), "--profile", args.profile, "--apply"], check=True)
                    break
            if not ready(ROOT):
                provision(ROOT, Path.home(), initial=not HELPER.exists() or not HOOK.exists())
            sudo(HELPER, "install")
            try:
                sync_committed(ROOT, Path.home())
            except (ValueError, subprocess.SubprocessError):
                # Repair a missing/outdated sudoers policy under normal admin authority.
                provision(ROOT, Path.home())
                sync_committed(ROOT, Path.home())
        elif args.delete_snapshot:
            sudo(HELPER, "delete-snapshot", args.delete_snapshot)
        elif any((args.verify, args.try_next, args.activate, args.rollback, args.snapshot)):
            action = next(flag for flag in ("verify", "try_next", "activate", "rollback", "snapshot") if getattr(args, flag))
            sudo(HELPER, action.replace("_", "-"))
            if args.verify:
                require(json.loads((BASE / "theme.json").read_text()) == request(ROOT, Path.home()),
                        "Limine theme differs from committed appearance; run csync")
        else:
            print("Plan: retain systemd-boot, reuse both Plymouth UKIs, install separate Limine EFI entry without changing BootOrder.")
        return 0
    except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print("Limine:", exc, file=sys.stderr)
        return 1

if __name__ == "__main__":
    sys.exit(main())
