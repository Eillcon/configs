#!/usr/bin/python3 -I
"""Root-owned Limine manager. Theme requests cannot supply paths or boot entries."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time

BASE = Path("/usr/local/lib/configs-limine")
HELPER = BASE / "manage"
ESP = Path("/boot")
DEST = ESP / "EFI/configs-limine"
CONFIG = DEST / "limine.conf"
BINARY = Path("/usr/share/limine/BOOTX64.EFI")
RECOVERY = ESP / "EFI/systemd/systemd-bootx64.efi"
LABEL = "Configs Limine"
KERNELS = ("linux-cachyos", "linux-cachyos-lts")
MARKER = "# configs: managed Limine menu\n"
HEX = re.compile(r"#[0-9a-fA-F]{6}")
DIGEST = re.compile(r"[0-9a-f]{64}")
SNAP = re.compile(r"[0-9]{14}")
THEME = BASE / "theme.json"

def require(ok, message):
    if not ok:
        raise ValueError(message)

def run(*args):
    return subprocess.run([str(a) for a in args], check=True, capture_output=True, text=True).stdout.strip()

def trusted(path, directory=False):
    s = path.lstat()
    require(s.st_uid == 0 and not s.st_mode & 0o022 and
            (stat.S_ISDIR(s.st_mode) if directory else stat.S_ISREG(s.st_mode) and s.st_nlink == 1),
            f"Unsafe path: {path}")

def atomic(path, data):
    if path.exists() or path.is_symlink():
        trusted(path)
        if path.read_bytes() == data:
            return
    fd, temp = tempfile.mkstemp(dir=path.parent, prefix=".configs-")
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            # FAT permissions are controlled by mount options, not chmod.
            if not path.is_relative_to(ESP):
                os.fchmod(stream.fileno(), 0o644)
            os.fsync(stream.fileno())
        os.replace(temp, path)
    finally:
        Path(temp).unlink(missing_ok=True)

def preflight():
    require(Path("/sys/firmware/efi/efivars").is_dir(), "UEFI required")
    require(run("bootctl", "--print-esp-path") == str(ESP), "Expected ESP at /boot")
    require(run("findmnt", "-n", "-o", "FSTYPE", "--mountpoint", ESP) == "vfat", "ESP must be mounted FAT")
    require(re.search(r"(?m)^\s*Secure Boot:\s+disabled\b", run("bootctl", "status", "--no-pager")), "Secure Boot must be disabled")
    require(run("findmnt", "-n", "-o", "FSTYPE", "--mountpoint", "/") == "btrfs", "Btrfs root required")
    for p in (BASE, ESP, ESP / "EFI"):
        trusted(p, True)
    trusted(RECOVERY)
    trusted(BINARY)
    if DEST.exists() or DEST.is_symlink():
        trusted(DEST, True)
        trusted(CONFIG)
        require(CONFIG.read_text().startswith(MARKER), "Refusing unmanaged Limine directory")

def uki(kernel):
    require(kernel in KERNELS, "Unknown kernel")
    return ESP / "EFI/Linux" / f"configs-{kernel}.efi"

def validate_theme(data):
    require(type(data) is dict and set(data) == {"background", "text", "accent", "wallpaper"}, "Unexpected theme fields")
    require(all(type(data[k]) is str and HEX.fullmatch(data[k]) for k in ("background", "text", "accent")), "Invalid theme colour")
    require(type(data["wallpaper"]) is str and DIGEST.fullmatch(data["wallpaper"]), "Invalid wallpaper ID")
    return data

def menu(theme, snapshots=()):
    validate_theme(theme)
    bg, fg, accent = (theme[k][1:] for k in ("background", "text", "accent"))
    lines = [MARKER.rstrip(), "timeout: 5", "default_entry: 1", "remember_last_entry: no",
             "interface_branding: Arch Linux", "term_background: 80" + bg,
             "term_foreground: " + fg, "term_foreground_bright: " + accent,
             "wallpaper: boot():/EFI/configs-limine/wallpaper.jpg", "wallpaper_style: stretched"]
    for kernel, title in zip(KERNELS, ("CachyOS", "CachyOS LTS")):
        lines.extend(("", "/" + title, "    protocol: efi", "    path: boot():/EFI/Linux/" + uki(kernel).name))
    lines.extend(("", "/systemd-boot (recovery)", "    protocol: efi", "    path: boot():/EFI/systemd/systemd-bootx64.efi"))
    for name in sorted(snapshots, reverse=True):
        require(SNAP.fullmatch(name), "Invalid snapshot name")
        lines.extend(("", "/Recovery snapshot " + name, "    protocol: efi",
                      "    path: boot():/EFI/configs-limine/snapshot-" + name + ".efi"))
    return ("\n".join(lines) + "\n").encode()

def snapshot_names():
    return [m.group(1) for p in DEST.glob("snapshot-*.efi")
            if (m := re.fullmatch(r"snapshot-([0-9]{14})\.efi", p.name)) and p.is_file()]

def refresh(theme=None, *, copy_binary=True):
    preflight()
    for kernel in KERNELS:
        path = uki(kernel)
        trusted(path)
        require(path.stat().st_size > 0, f"Empty UKI: {path}")
    if theme is None:
        trusted(THEME)
        theme = json.loads(THEME.read_text())
    validate_theme(theme)
    image = BASE / ("wallpaper-" + theme["wallpaper"] + ".jpg")
    trusted(image)
    require(image.stat().st_size <= 8 * 1024**2, "Wallpaper too large")
    if not DEST.exists():
        DEST.mkdir(mode=0o755)
        # Establish ownership before any further writes.
        atomic(CONFIG, MARKER.encode())
    if copy_binary:
        atomic(DEST / "limine_x64.efi", BINARY.read_bytes())
    atomic(DEST / "wallpaper.jpg", image.read_bytes())
    atomic(CONFIG, menu(theme, snapshot_names()))
    atomic(THEME, (json.dumps(theme, sort_keys=True) + "\n").encode())

def boot_entries():
    return run("efibootmgr", "-v")

def entry_id(entries, label=LABEL, path=r"\EFI\configs-limine\limine_x64.efi"):
    matches = []
    for line in entries.splitlines():
        m = re.match(r"Boot([0-9A-Fa-f]{4})\*?\s+" + re.escape(label) + r"\s+", line)
        if m:
            require(path.lower() in line.lower(), "Conflicting firmware entry label")
            matches.append(m[1].upper())
    require(len(matches) <= 1, "Duplicate firmware entries; review manually")
    return matches[0] if matches else None

def register():
    entries = boot_entries()
    existing = entry_id(entries)
    if existing:
        return existing
    partition = run("findmnt", "-n", "-o", "SOURCE", "--mountpoint", ESP)
    disk = run("lsblk", "-ndo", "PKNAME", partition)
    number = run("lsblk", "-ndo", "PARTN", partition)
    require(re.fullmatch(r"[a-zA-Z0-9_-]+", disk) and number.isdecimal(), "Unable to identify ESP partition")
    # --create-only creates NVRAM entry without changing BootOrder.
    order = re.search(r"(?m)^BootOrder: ([0-9A-Fa-f,]+)$", entries)
    require(order, "Cannot read original firmware BootOrder")
    run("efibootmgr", "--create-only", "--disk", "/dev/" + disk, "--part", number,
        "--label", LABEL, "--loader", r"\EFI\configs-limine\limine_x64.efi")
    after = boot_entries()
    current_order = re.search(r"(?m)^BootOrder: ([0-9A-Fa-f,]+)$", after)
    if not current_order or current_order[1].upper() != order[1].upper():
        run("efibootmgr", "--bootorder", order[1])
        raise ValueError("Firmware altered BootOrder during create-only; original order restored, review before proceeding")
    result = entry_id(after)
    require(result, "Firmware entry not registered")
    return result

def choose_default(entries, entry):
    order = re.search(r"(?m)^BootOrder: ([0-9A-Fa-f,]+)$", entries)
    require(order, "Cannot read BootOrder")
    return ",".join([entry, *[i.upper() for i in order[1].split(",") if i.upper() != entry]])

def systemd_entry(entries):
    matches = []
    for line in entries.splitlines():
        m = re.match(r"Boot([0-9A-Fa-f]{4})\*?\s+", line)
        if m and r"\efi\systemd\systemd-bootx64.efi" in line.lower():
            matches.append(m[1].upper())
    require(len(matches) == 1, "Expected one existing systemd-boot firmware entry")
    return matches[0]

def snapshot_cmdline(text, subvol_id):
    args = text.strip().split()
    require(sum(x.startswith("root=") for x in args) == 1, "Missing/ambiguous root device")
    flags = [x for x in args if x.startswith("rootflags=")]
    require(len(flags) <= 1, "Ambiguous rootflags")
    options = [x for x in (flags[0].split("=", 1)[1].split(",") if flags else [])
               if x and not x.startswith(("subvol=", "subvolid="))]
    return " ".join([x for x in args if not x.startswith("rootflags=")] +
                    ["rootflags=" + ",".join([*options, "subvolid=" + str(subvol_id)])]) + "\n"

def snapshot_fstab(text, subvol_id):
    lines, roots = [], 0
    for line in text.splitlines():
        fields = line.split()
        if fields and not fields[0].startswith("#") and len(fields) >= 4:
            if fields[1] == "/":
                require(fields[2] == "btrfs", "Unexpected root fstab")
                roots += 1
                opts = [x for x in fields[3].split(",") if not x.startswith(("subvol=", "subvolid="))]
                fields[3] = ",".join([*opts, "subvolid=" + str(subvol_id)])
                line = "\t".join(fields)
            elif fields[1] == "/boot":
                fields[3] = ",".join([x for x in fields[3].split(",") if x not in ("rw", "ro")] + ["ro"])
                line = "\t".join(fields)
        lines.append(line)
    require(roots == 1, "Expected one explicit root in fstab")
    return "\n".join(lines) + "\n"

def snapshot():
    preflight()
    require(DEST.is_dir(), "Install Limine first")
    require(not Path("/var/lib/pacman/db.lck").exists(), "Package transaction active")
    fsroot = run("findmnt", "-n", "-o", "FSROOT", "--mountpoint", "/")
    require(fsroot != "/" and not fsroot.startswith("/configs-recovery-"),
            "Snapshot requires a named live root subvolume")
    for path in ("/etc", "/usr", "/var/lib/pacman"):
        require(run("findmnt", "-n", "-o", "TARGET", "--target", path) == "/",
                f"Separate critical mount {path}; review snapshot layout")
    require(len(snapshot_names()) < 2, "Two recovery snapshots retained; remove one first")
    # Use the currently running selected kernel, avoiding outdated ESP/module pairs.
    release = os.uname().release
    kernel = (Path("/usr/lib/modules") / release / "pkgbase").read_text().strip()
    require(kernel in KERNELS, "Boot a selected kernel before creating recovery snapshot")
    cmdline_path = Path("/etc/kernel/cmdline-configs-plymouth")
    cfg = Path("/etc/mkinitcpio-configs-plymouth.conf")
    for p in (cmdline_path, cfg, ESP / ("vmlinuz-" + kernel)):
        trusted(p)
    # Confirm disk kernel version matches the running module tree (mkinitcpio
    # uses -k release rather than whichever vmlinuz is on the ESP).
    require((Path("/usr/lib/modules") / release / "vmlinuz").is_file(), "Running kernel image no longer installed")
    require(shutil.disk_usage(ESP).free > uki(kernel).stat().st_size * 2 + 64*1024**2, "Insufficient ESP space")
    name = time.strftime("%Y%m%d%H%M%S", time.gmtime())
    source = run("findmnt", "-n", "-o", "SOURCE", "--mountpoint", "/").split("[", 1)[0]
    with tempfile.TemporaryDirectory(prefix="configs-btrfs-", dir="/run") as temp:
        top = Path(temp)
        run("mount", "-o", "subvolid=5", source, top)
        target = top / ("configs-recovery-" + name)
        image = DEST / ("snapshot-" + name + ".efi")
        created = False
        try:
            run("btrfs", "subvolume", "snapshot", "/", target)
            created = True
            sid = run("btrfs", "inspect-internal", "rootid", target)
            require(sid.isdecimal(), "Cannot determine snapshot subvolume ID")
            fstab = target / "etc/fstab"
            trusted(fstab)
            atomic(fstab, snapshot_fstab(fstab.read_text(), sid).encode())
            # Do not allow the snapshot to manage the shared live ESP.
            hook = target / "etc/pacman.d/hooks/99-configs-limine.hook"
            hook.unlink(missing_ok=True)
            with tempfile.TemporaryDirectory(prefix="configs-recovery-", dir="/run") as work:
                cmd = Path(work) / "cmdline"
                cmd.write_text(snapshot_cmdline(cmdline_path.read_text(), sid))
                staged = Path(work) / "snapshot.efi"
                run("mkinitcpio", "-c", cfg, "-k", release, "--cmdline", cmd, "-U", staged)
                run("bootctl", "kernel-inspect", staged)
                atomic(image, staged.read_bytes())
            refresh()
        except BaseException:
            image.unlink(missing_ok=True)
            if CONFIG.exists() and THEME.exists():
                atomic(CONFIG, menu(json.loads(THEME.read_text()), snapshot_names()))
            if created:
                run("btrfs", "subvolume", "delete", target)
            raise
        finally:
            run("umount", top)
    print("Recovery snapshot:", name)

def delete_snapshot(name):
    require(SNAP.fullmatch(name), "Invalid snapshot ID")
    require(not run("findmnt", "-n", "-o", "FSROOT", "--mountpoint", "/").startswith("/configs-recovery-"),
            "Return to live system before deleting snapshots")
    require(name in snapshot_names(), "No matching managed snapshot")
    source = run("findmnt", "-n", "-o", "SOURCE", "--mountpoint", "/").split("[", 1)[0]
    with tempfile.TemporaryDirectory(prefix="configs-btrfs-", dir="/run") as temp:
        top = Path(temp)
        run("mount", "-o", "subvolid=5", source, top)
        try:
            target = top / ("configs-recovery-" + name)
            trusted(target, True)
            run("btrfs", "subvolume", "show", target)
            # Remove menu exposure before removing the paired root/image.
            trusted(THEME)
            atomic(CONFIG, menu(json.loads(THEME.read_text()), [x for x in snapshot_names() if x != name]))
            run("btrfs", "subvolume", "delete", target)
            (DEST / ("snapshot-" + name + ".efi")).unlink()
            refresh()
        finally:
            run("umount", top)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("install", "refresh", "theme", "verify", "try-next", "activate", "rollback", "snapshot", "delete-snapshot"))
    parser.add_argument("snapshot_id", nargs="?")
    args = parser.parse_args()
    try:
        require(os.geteuid() == 0, "Root required")
        require((args.action == "delete-snapshot" and args.snapshot_id is not None and SNAP.fullmatch(args.snapshot_id)) or
                (args.action != "delete-snapshot" and args.snapshot_id is None), "Unexpected snapshot ID")
        os.environ["PATH"] = "/usr/bin:/usr/sbin"
        os.umask(0o077)
        trusted(BASE, True)
        fd = os.open(BASE / "lock", os.O_CREAT | os.O_NOFOLLOW | os.O_RDWR, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX)
            # Rollback must remain available even if Limine files are broken.
            if args.action != "rollback":
                preflight()
            if args.action == "theme":
                import signal
                signal.alarm(10)
                data = sys.stdin.buffer.read(4097)
                signal.alarm(0)
                require(len(data) <= 4096 and CONFIG.exists(), "Invalid theme request or Limine not installed")
                refresh(validate_theme(json.loads(data)), copy_binary=False)
            elif args.action in ("install", "refresh"):
                if args.action == "install":
                    systemd_entry(boot_entries())
                refresh()
                if args.action == "install":
                    print("Limine firmware entry:", register())
            elif args.action == "snapshot":
                snapshot()
            elif args.action == "delete-snapshot":
                delete_snapshot(args.snapshot_id)
            else:
                entries = boot_entries()
                recovery = systemd_entry(entries)
                limine = None if args.action == "rollback" else entry_id(entries)
                if args.action == "rollback":
                    run("efibootmgr", "--bootorder", choose_default(entries, recovery))
                    run("efibootmgr", "--delete-bootnext") if "BootNext:" in entries else None
                else:
                    require(limine, "Limine firmware entry absent")
                    if args.action == "try-next":
                        run("efibootmgr", "--bootnext", limine)
                    elif args.action == "activate":
                        require(re.search(r"(?mi)^BootCurrent: " + limine + r"$", entries), "Boot Limine successfully before activating")
                        order = choose_default(entries, limine)
                        if recovery not in order.split(","):
                            order += "," + recovery
                        run("efibootmgr", "--bootorder", order)
                    else:
                        trusted(THEME)
                        require(CONFIG.read_bytes() == menu(json.loads(THEME.read_text()), snapshot_names()), "Menu differs from managed state")
                        require((DEST / "limine_x64.efi").read_bytes() == BINARY.read_bytes(), "Limine binary outdated")
                        theme = validate_theme(json.loads(THEME.read_text()))
                        require((DEST / "wallpaper.jpg").read_bytes() == (BASE / ("wallpaper-" + theme["wallpaper"] + ".jpg")).read_bytes(), "Limine wallpaper differs")
                        for name in snapshot_names():
                            run("bootctl", "kernel-inspect", DEST / ("snapshot-" + name + ".efi"))
                        for kernel in KERNELS:
                            run("bootctl", "kernel-inspect", uki(kernel))
                        print("Verified Limine menu, UKIs, firmware entry and systemd-boot recovery.")
                print(boot_entries())
        finally:
            os.close(fd)
        return 0
    except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print("Limine:", exc, file=sys.stderr)
        return 1

if __name__ == "__main__":
    sys.exit(main())
