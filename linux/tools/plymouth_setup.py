"""Persistent Plymouth migration for the reviewed UKI layout."""
import argparse
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from boot import (preflight, root_read, root_exists, run, output, verify_uki,
                  replace_preset, require, ORIGINAL, CMDLINE, PLYMOUTH_CONFIG, PLYMOUTH_CMDLINE)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--apply", action="store_true")
    p.add_argument("--profile", choices=("vm", "laptop", "desktop"), default="vm")
    args = p.parse_args()
    files, original_hash, free = preflight(args.profile)
    require(all(exists and original == candidate for _, _, original, candidate, _, exists in files),
            "Provision managed UKIs first")
    run("pacman", "-Q", "plymouth")
    config = root_read(Path("/etc/mkinitcpio.conf"))
    matches = re.findall(r"(?m)^HOOKS=\(([^\n]*)\)$", config)
    require(len(matches) == 1 and "kms" in matches[0].split(), "Unexpected HOOKS layout")
    hooks = matches[0].split()
    if "plymouth" not in hooks:
        hooks.insert(hooks.index("kms") + 1, "plymouth")
    config = re.sub(r"(?m)^HOOKS=\([^\n]*\)$", "HOOKS=(" + " ".join(hooks) + ")", config)
    cmdline = root_read(CMDLINE).strip().split()
    cmdline = " ".join(cmdline + [x for x in ("quiet", "splash") if x not in cmdline]) + "\n"
    require(free > sum(int(output("sudo", "stat", "-c", "%s", str(f[4]))) for f in files) + 128*1024**2,
            "Insufficient ESP space for staged images")
    print("Plan: build and inspect both Plymouth UKIs before replacing managed entries; retain Arch and test UKIs.")
    if not args.apply:
        return
    for path, content in ((PLYMOUTH_CONFIG, config), (PLYMOUTH_CMDLINE, cmdline)):
        if root_exists(path):
            require(root_read(path) == content, f"Existing managed file differs: {path}")
        else:
            run("sudo", "tee", str(path), input=content.encode(), stdout=subprocess.DEVNULL)
    with tempfile.TemporaryDirectory(prefix="configs-plymouth-") as tmp:
        staged = []
        for kernel, preset, original, _, target, _ in files:
            candidate = re.sub(r'(?m)^default_cmdline=.*$', f'default_cmdline="{PLYMOUTH_CMDLINE}"', original)
            candidate = re.sub(r'(?m)^default_config=.*\n?', '', candidate)
            candidate += f'\ndefault_config="{PLYMOUTH_CONFIG}"\n'
            image = Path(tmp) / target.name
            run("sudo", "mkinitcpio", "-c", str(PLYMOUTH_CONFIG), "-k", "/boot/vmlinuz-"+kernel,
                "--cmdline", str(PLYMOUTH_CMDLINE), "-U", str(image))
            verify_uki(image)
            staged.append((preset, original, candidate, target, image))
        for preset, original, candidate, target, image in staged:
            backup = output("sudo", "mktemp", str(target)+".backup.XXXXXXXX")
            run("sudo", "cp", str(target), backup)
            preset_backup = None
            staging = str(target)+".staging"
            try:
                if candidate != original:
                    preset_backup = replace_preset(preset, candidate, original)
                run("sudo", "cp", str(image), staging)
                verify_uki(Path(staging))
                run("sudo", "mv", "-T", staging, str(target))
                verify_uki(target)
            except BaseException:
                run("sudo", "cp", backup, str(target))
                if preset_backup:
                    run("sudo", "cp", preset_backup, str(preset))
                raise
            finally:
                run("sudo", "rm", "-f", staging)
            print("Recovery backup:", backup)
    require(output("sudo", "sha256sum", str(ORIGINAL)).split()[0] == original_hash, "Original Arch changed")
    run("sudo", "bootctl", "list", "--no-pager")

if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        print(exc, file=sys.stderr)
        sys.exit(1)
