# configs

Personal Linux, application and hardware configurations.

- `linux/`: system setup, central package/selection manifests and installation orchestration.
- `apps/`: independent application configurations.
- `hardware/`: device-specific configurations.

Goal: reproduce the selected environment on a new computer using a single Linux installer, Chezmoi and Mise. Initial target: Arch-based distributions.

See [AGENTS.md](AGENTS.md) for fixed requirements, [AUDIT.md](AUDIT.md) for the historical audit, and [PROGRESS.md](PROGRESS.md) for the rework checkpoint. Previous implementation: https://github.com/Eillcon/old_configs.

Status: Stages 2 and 3 VM package/boot checks accepted by user. Stage 4 shell/application configuration implemented; VM runtime gate pending.
