# Linux

System setup and orchestration. Stage 1 rework: read-only resolver and centralized manifests.

- `selections.toml`: editable system and role/application selections. Historical Stage 7 choices are a candidate, not permission to install.
- `packages.toml`: central Arch package mapping for base, reusable application/shell modules, profiles and future selected kernels. The historical package inventory is retained for comparison, not claimed minimal.
- `components/`: Linux-owned shell configuration metadata.
- `../apps/*/module.toml`: independent application capabilities; package lists belong in the central manifest.
- `../hardware/*/profile.toml`: per-machine selection overrides; optional monitors.lua overrides the nonempty shared fallback.
- `tools/resolve.py`: Python 3.11+, no dependencies beyond standard library, no writes or installation.

From repository root:

```sh
python3 linux/tools/resolve.py --profile vm
python3 linux/tools/resolve.py --all
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s linux/tests -v
```

The candidate plan always reports `install_ready: false`. No installer, Chezmoi deployment, shell configuration, actual package transactions or Stage 8 features are implemented by this checkpoint. Kernel choices, exact GPU policies, and phase-specific package requirements remain open. See [progress](../PROGRESS.md).

## Stage 2: selected configuration deployment (test home only)

Stage 2 is intentionally limited to a disposable private directory outside your real home. Install Chezmoi from the Arch repositories on the test VM first. The stage does not install packages, run Mise, alter shell or compositor state, or start/reload a session.

```sh
cd ~/configs
sudo pacman -Syu --needed chezmoi
./linux/check.sh --require-chezmoi
test_home=$(mktemp -d)
./linux/sync.sh --test-home "$test_home" --profile vm --dry-run
./linux/sync.sh --test-home "$test_home" --profile vm --apply
./linux/sync.sh --test-home "$test_home" --verify
./linux/sync.sh --test-home "$test_home" --apply
```

Only successful apply saves the test home's profile. Subsequent calls may omit it. Default action is a diff; no selection state written during preview/verify. Actual files are managed by an ephemeral Chezmoi source built from each selected module's sibling `deploy.toml` (source-to-home-file mapping), not duplicated in the repository. No scripts, symlinks, hard-linked files, recursive removals or external sources are permitted. Inactive targets remain untouched. Currently the historically identical Mise config and two Yazi files are deployable. Foot has appearance placeholders; shell and compositor configs are deferred to later complete stages rather than deploying incomplete live configurations.

Existing differing files are refused by default. In the disposable home, inspect the diff before explicitly allowing replacement with `--replace-existing`. On failure the wrapper restores captured regular-file contents, modes, previous state and removes only newly created managed files/empty directories; retained backup JSON files contain pre-apply bytes and must remain private. After interruption use:

```sh
./linux/sync.sh --test-home "$test_home" --recover
```

Use an idle disposable home, not a shared or concurrently edited directory. Apply/recovery writers are serialized with a lock; previews are not a concurrent snapshot. The journal handles process interruptions but is not a filesystem snapshot or a power-loss guarantee; ACLs/xattrs are not captured. Standard home-relative targets only; nonstandard active XDG and real-home deployment are not supported in this stage. Live Chezmoi gate remains open until the genuine integration test runs without skips. Test doubles exercise Python transaction logic only.

Chezmoi references: https://www.chezmoi.io/reference/source-state-attributes/ and https://www.chezmoi.io/reference/commands/managed/ (target naming and file inventory); https://www.chezmoi.io/reference/commands/apply/ and https://www.chezmoi.io/reference/commands/verify/ (apply/verify).
