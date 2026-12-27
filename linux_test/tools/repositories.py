"""Explicit, conservative repository provisioning on plain Arch.

Only the generic CachyOS repository is provisioned here. Arch repositories
retain precedence; CachyOS packages are signed and selected explicitly.
"""
from pathlib import Path
import re
import subprocess
import tempfile

from resolve import require

FINGERPRINT = "882DCFE48E2051D48E2562ABF3B607488DB35A47"
CACHY_REPO = "cachyos"
CACHY_SERVER = "https://mirror.cachyos.org/repo/x86_64/cachyos"
ARCH_REPOS = {"core", "extra", "multilib"}
CACHY_REPOS = {"cachyos", "cachyos-v3", "cachyos-v4", "cachyos-znver4"}


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def output(*args):
    return run(*args, capture_output=True, text=True).stdout.strip()


def repo_order(config=None):
    args = ["pacman-conf"]
    if config is not None:
        args += ["--config", str(config)]
    return output(*args, "--repo-list").splitlines()


def check_order(repos):
    require("core" in repos and "extra" in repos, "Required Arch repositories missing")
    # Do not approve a configuration that gives CachyOS precedence over Arch.
    arch_positions = [i for i, r in enumerate(repos) if r in ARCH_REPOS]
    cachy_positions = [i for i, r in enumerate(repos) if r.startswith("cachyos")]
    require(not cachy_positions or min(cachy_positions) > max(arch_positions),
            "CachyOS precedes Arch repositories; review repository order manually")



def check_signature_policy(repo):
    # pacman-conf prints the effective policy, not simply the original line.
    tokens = set(output("pacman-conf", "--repo", repo, "SigLevel").split())
    require(bool(tokens & {"Required", "PackageRequired"}) and
            not tokens & {"Never", "Optional", "TrustAll", "PackageNever",
                          "PackageOptional", "PackageTrustAll"},
            f"{repo}: package signatures must be required and trusted")


def append_cachyos(text, repos):
    check_order(repos)
    require(not any(r.startswith("cachyos") for r in repos),
            "Existing CachyOS setup must be reviewed; not overwritten")
    require(not re.search(r"(?m)^\s*\[cachyos\]\s*$", text),
            "CachyOS already defined in configuration")
    return (text.rstrip("\n") + "\n\n# configs: explicit CachyOS kernel source, after Arch repositories.\n"
            "[cachyos]\n"
            "SigLevel = Required DatabaseOptional TrustedOnly\n"
            f"Server = {CACHY_SERVER}\n"
            "# Explicitly named packages may be installed; normal upgrades remain enabled.\n"
            "Usage = Sync Search Upgrade\n")


def enable_multilib_text(text, repos):
    require("multilib" not in repos, "Multilib already active")
    lines = text.splitlines(keepends=True)
    matches = [i for i, line in enumerate(lines) if line.strip() == "#[multilib]"]
    require(len(matches) == 1, "Custom multilib stanza; review manually")
    i = matches[0]
    require(i + 1 < len(lines) and lines[i+1].strip() == "#Include = /etc/pacman.d/mirrorlist",
            "Custom multilib Include; review manually")
    lines[i] = lines[i].replace("#", "", 1)
    lines[i+1] = lines[i+1].replace("#", "", 1)
    return "".join(lines)


def validate_fingerprint(colons):
    primaries = []
    awaiting = False
    for line in colons.splitlines():
        fields = line.split(":")
        if fields[0] == "pub":
            require(len(fields) > 1 and fields[1] not in {"r", "e", "d", "i"},
                    "Signing key revoked, expired, disabled or invalid")
            awaiting = True
        elif fields[0] == "fpr" and awaiting:
            primaries.append(fields[9] if len(fields) > 9 else "")
            awaiting = False
        elif fields[0] == "sub":
            awaiting = False
    require(primaries == [FINGERPRINT], "Unexpected CachyOS primary signing fingerprint")


def trust_cachyos():
    # Full fingerprint published by CachyOS; do not blindly trust a short key ID.
    gpgdir = output("pacman-conf", "GPGDir")
    require(gpgdir == "/etc/pacman.d/gnupg" or gpgdir == "/etc/pacman.d/gnupg/",
            "Custom pacman keyring path; review manually")
    run("sudo", "pacman-key", "--keyserver", "hkps://keyserver.ubuntu.com", "--recv-keys", FINGERPRINT)
    keys = output("sudo", "gpg", "--homedir", gpgdir, "--batch", "--with-colons",
                  "--fingerprint", FINGERPRINT)
    validate_fingerprint(keys)
    run("sudo", "pacman-key", "--lsign-key", FINGERPRINT)


def provision(enable_cachy, enable_multi):
    if not enable_cachy and not enable_multi:
        return
    path = Path("/etc/pacman.conf")
    require(not path.is_symlink() and path.is_file() and path.stat().st_uid == 0,
            "Unexpected pacman.conf; review manually")
    original = path.read_bytes()
    text = original.decode("utf-8")
    repos = repo_order()
    check_order(repos)
    candidate = text
    if enable_multi:
        candidate = enable_multilib_text(candidate, repos)
    if enable_cachy:
        candidate = append_cachyos(candidate, repos)
    with tempfile.TemporaryDirectory(prefix="configs-pacman-") as d:
        rendered = Path(d) / "pacman.conf"
        rendered.write_text(candidate)
        expected = set(repos) | ({"multilib"} if enable_multi else set()) | ({"cachyos"} if enable_cachy else set())
        actual = repo_order(rendered)
        require(set(actual) == expected and len(actual) == len(expected),
                "Candidate changes unexpected repository membership")
        require([r for r in actual if r in repos] == repos, "Candidate changes existing repository order")
        check_order(actual)
        if enable_cachy:
            trust_cachyos()
        require(path.read_bytes() == original, "pacman.conf changed concurrently; retry")
        # Preserve original metadata and bytes in a numbered backup; atomic rename
        # for config replacement. No pacman database or packages touched here.
        backup = output("sudo", "mktemp", "/etc/pacman.conf.configs-backup.XXXXXXXX")
        run("sudo", "cp", "--preserve=all", "--", str(path), backup)
        staging = output("sudo", "mktemp", "/etc/.configs-pacman.XXXXXXXX")
        try:
            run("sudo", "cp", "--preserve=all", "--", str(path), staging)
            # Copy contents into the root-owned staging entry without changing its metadata.
            run("sudo", "tee", staging, input=candidate.encode(), stdout=subprocess.DEVNULL)
            require(path.read_bytes() == original, "pacman.conf changed concurrently; retry")
            run("sudo", "mv", "-T", "--", staging, str(path))
        finally:
            run("sudo", "rm", "-f", "--", staging)
        require(repo_order() == actual, f"Repository verification failed; backup: {backup}")
        print(f"Repository configuration saved. Original backup: {backup}", flush=True)
