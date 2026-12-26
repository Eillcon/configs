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
