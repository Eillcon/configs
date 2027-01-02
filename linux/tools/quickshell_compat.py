"""Repair Quickshell's Qt ABI mismatch without updating or pinning the OS."""
import argparse
from dataclasses import dataclass
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import tempfile

from resolve import require

BINARY = Path("/usr/bin/quickshell")
PACKAGING = "https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git"
VERSION = re.compile(r"^[0-9][a-zA-Z0-9.+_:-]*-[0-9][a-zA-Z0-9.]*$")


@dataclass(frozen=True)
class Probe:
    state: str
    detail: str


def query(*args):
    return subprocess.run(args, capture_output=True, text=True, timeout=30,
                          env={**os.environ, "LC_ALL": "C"})


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def probe(binary=BINARY):
    """The upstream v0.3.2 CLI check exits before creating a graphical session."""
    try:
        result = query(str(binary), "--private-check-compat")
    except (OSError, subprocess.TimeoutExpired) as exc:
        return Probe("unknown", str(exc))
    detail = (result.stdout + "\n" + result.stderr).strip()
    if result.returncode == 0 and not detail:
        return Probe("compatible", "Quickshell matches installed Qt")
    if "Quickshell was built against Qt" in detail and "system has updated to Qt" in detail:
        return Probe("mismatch", detail)
    if ("symbol lookup error" in detail and ("Qt_6" in detail or "libQt6" in detail)
            or "error while loading shared libraries" in detail and "libQt6" in detail):
        return Probe("mismatch", detail)
    return Probe("unknown", detail or f"Compatibility probe exited {result.returncode}")


def confirm(prompt):
    return sys.stdin.isatty() and input(prompt + " [y/N] ").strip().lower() in ("y", "yes")


def installed_version():
    result = query("pacman", "-Q", "quickshell")
    fields = result.stdout.split()
    require(result.returncode == 0 and len(fields) == 2 and fields[0] == "quickshell",
            "Automatic repair requires the stable quickshell package, not an alternate build")
    require(VERSION.fullmatch(fields[1]), "Unexpected installed Quickshell version")
    owner = query("pacman", "-Qoq", str(BINARY))
    require(owner.returncode == 0 and owner.stdout.strip() == "quickshell",
            "Quickshell executable is not owned by the stable package")
    return fields[1]


def repo_version(target):
    result = query("pacman", "-Si", "--", target)
    if result.returncode:
        return None
    match = re.search(r"(?m)^Version\s*:\s*(\S+)\s*$", result.stdout)
    require(match and VERSION.fullmatch(match[1]), "Unexpected repository package version")
    return match[1]


def at_least_release(candidate, current):
    # CachyOS may add a higher package release suffix than Extra, but a
    # same-upstream-version repair is not a downgrade of Quickshell itself.
    result = query("vercmp", candidate.rsplit("-", 1)[0], current.rsplit("-", 1)[0])
    require(result.returncode == 0, "Cannot compare Quickshell versions")
    return int(result.stdout.strip()) >= 0


def repo_candidates(current):
    result = query("pacman-conf", "--repo-list")
    require(result.returncode == 0, "Cannot inspect existing repositories")
    candidates = []
    for repo in result.stdout.splitlines():
        require(re.fullmatch(r"[a-zA-Z0-9_.+-]+", repo), "Unexpected repository name")
        target = repo + "/quickshell"
        version = repo_version(target)
        if version and at_least_release(version, current):
            candidates.append((target, version))
    return candidates


def package_guard():
    require(not Path("/etc/pacman.d/hooks/99-configs-limine.hook").exists(),
            "Legacy configs boot hook detected; refusing package transaction")
    pending = query("pacman", "-Qu")
    require(pending.returncode in (0, 1) and not pending.stderr.strip(),
            "Cannot check pending OS updates")
    # Only Quickshell itself may be pending: the repair is specifically for it.
    require(all(line.split()[0] == "quickshell" for line in pending.stdout.splitlines() if line.strip()),
            "Pending OS updates; complete a normal CachyOS update first")


def package_archive(directory, version):
    matches = []
    for file in directory.glob("quickshell-*.pkg.tar*"):
        if not file.is_file() or file.name.endswith((".sig", ".part")):
            continue
        result = query("pacman", "-Qp", "--", str(file))
        if result.returncode == 0 and result.stdout.split() == ["quickshell", version]:
            matches.append(file)
    require(len(matches) == 1, f"Expected exactly one stable Quickshell {version} package")
    return matches[0]


def archive_probe(archive, directory):
    # Only extract the executable, never run package install scripts, and
    # never extract as root. It links against the target system's actual Qt.
    directory.mkdir(mode=0o700)
    run("bsdtar", "-xf", str(archive), "-C", str(directory), "usr/bin/quickshell")
    binary = directory / "usr/bin/quickshell"
    require(binary.is_file() and not binary.is_symlink(), "Missing package executable")
    return probe(binary)


def verify():
    result = probe()
    require(result.state == "compatible", result.detail + "\nRun: python3 ~/configs/linux/tools/quickshell_compat.py --repair")
    print(result.detail)


def try_repository(target, version):
    with tempfile.TemporaryDirectory(prefix="configs-qs-repo-") as temporary:
        root = Path(temporary)
        # Use pacman's own cache and signature policy, including DownloadUser.
        # A private mode-0700 user directory cannot be used by the downloader.
        run("sudo", "pacman", "-Sw", "--", target)
        caches = query("pacman-conf", "CacheDir")
        require(caches.returncode == 0, "Cannot determine pacman package cache")
        archive = None
        for cache in caches.stdout.splitlines():
            try:
                archive = package_archive(Path(cache), version)
                break
            except ValueError:
                continue
        require(archive is not None, "Downloaded repository package not found in pacman cache")
        result = archive_probe(archive, root / "probe")
        if result.state != "compatible":
            print(f"{target} {version} rejected before installation: {result.detail}", file=sys.stderr)
            return False
        package_guard()
        require(repo_version(target) == version, "Repository package changed during repair; retry")
        run("sudo", "pacman", "-S", "--", target)
        verify()
        return True


def rebuild(version):
    with tempfile.TemporaryDirectory(prefix="configs-qs-build-") as temporary:
        root = Path(temporary)
        source = root / "source"
        # The exact stable Arch packaging tag, never AUR -git or upstream master.
        run("git", "clone", "--depth", "1", "--branch", version, "--", PACKAGING, str(source))
        metadata = (source / ".SRCINFO").read_text()
        fields = dict(re.findall(r"(?m)^\s*(pkgbase|pkgname|pkgver|pkgrel|epoch)\s*=\s*(\S+)\s*$", metadata))
        declared = (fields.get("epoch", "") + ":" if fields.get("epoch", "0") != "0" else "") + fields.get("pkgver", "") + "-" + fields.get("pkgrel", "")
        require(fields.get("pkgbase") == fields.get("pkgname") == "quickshell" and declared == version,
                "Stable packaging metadata does not match selected version")
        print(f"Review the official Arch packaging files in {source} before approving the build.")
        print(f"Recipe: {source / 'PKGBUILD'}")
        require(confirm("Build the reviewed stable Quickshell package against installed Qt?"),
                "Local rebuild declined; existing package and shell left in place")
        package_guard()
        if query("pacman", "-T", "base-devel").returncode != 0:
            run("sudo", "pacman", "-S", "--needed", "--", "base-devel")
        # Build as the normal user; retain makepkg checksums/signature checks.
        # Do not install until the resulting native executable passes its probe.
        dest = root / "packages"
        dest.mkdir()
        run("makepkg", "--syncdeps", "--cleanbuild", cwd=source,
            env={**os.environ, "PKGDEST": str(dest)})
        archive = package_archive(dest, version)
        result = archive_probe(archive, root / "probe")
        require(result.state == "compatible", "Rebuilt package failed Qt probe: " + result.detail)
        package_guard()
        require(confirm("Install the validated local Quickshell package?"),
                "Local package installation declined; existing package left in place")
        run("sudo", "pacman", "-U", "--", str(archive))
        verify()


def reconcile(*, repair=False):
    result = probe()
    if result.state == "compatible":
        print(result.detail)
        return False
    require(result.state == "mismatch", "Cannot establish Quickshell compatibility: " + result.detail)
    print(result.detail, file=sys.stderr)
    require(repair, "Quickshell Qt mismatch; run quickshell_compat.py --repair")
    require(os.geteuid() != 0, "Run repair as the normal user, not root")
    require(platform.freedesktop_os_release().get("ID") == "cachyos", "Repair targets CachyOS")
    current = installed_version()
    package_guard()
    candidates = repo_candidates(current)
    if candidates:
        require(confirm("Download and test compatible stable Quickshell repository packages?"),
                "Repository repair declined; existing package and shell left in place")
        for target, version in candidates:
            # Download errors are not evidence of incompatibility. Do not silently
            # fall back to a build after a signature or repository error.
            if try_repository(target, version):
                print("Quickshell repaired. Log out and back in when convenient to reload the binary.")
                return True
    stable = repo_version("extra/quickshell")
    require(stable and at_least_release(stable, current),
            "No suitable stable Arch packaging version; wait for a compatible repository package")
    require(confirm(f"No compatible repository binary. Fetch the official Extra {stable} build recipe?"),
            "Local rebuild declined; existing package and shell left in place")
    rebuild(stable)
    print("Quickshell repaired. Log out and back in when convenient to reload the binary.")
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repair", action="store_true", help="Offer a validated repository or stable local repair")
    args = parser.parse_args()
    try:
        reconcile(repair=args.repair)
    except (ValueError, OSError, EOFError, subprocess.SubprocessError) as exc:
        print(f"Quickshell compatibility: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
