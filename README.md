# configs

Personal Linux, application and hardware configurations.

- `linux/`: system setup, central package/selection manifests and installation orchestration.
- `apps/`: independent application configurations.
- `hardware/`: device-specific configurations.

Goal: reproduce the selected environment on a new computer using a single Linux installer, Chezmoi and Mise. Initial target: Arch-based distributions.

See [AGENTS.md](AGENTS.md) for fixed requirements, [ROADMAP.md](ROADMAP.md) for the approved implementation stages and settings scope, [AUDIT.md](AUDIT.md) for the historical audit, and [PROGRESS.md](PROGRESS.md) for actual implementation and verification checkpoints. Previous implementation: https://github.com/Eillcon/old_configs.

Status: Stage 11A settings foundation and Stage 11B appearance editor preview/navigation verified on the VM (108 tests passed at the last reported checkpoint); Apply/persistence and other outstanding gates remain open. Next: Stage 11C.0 as defined in ROADMAP.md. See PROGRESS.md for the exact state and caveats of each earlier stage.
