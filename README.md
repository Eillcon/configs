# configs

Personal Linux, application and hardware configurations.

- `linux/`: desktop setup, central package/selection manifests and installation orchestration.
- `apps/`: independent application configurations.
- `hardware/`: device-specific configurations.

Goal: reproduce the personal desktop on an existing CachyOS installation using Chezmoi and Mise. CachyOS owns the operating system and hardware provisioning. See [linux/README.md](linux/README.md) for install/update instructions.

- `impasto/`: vendored reference only; its installer is not invoked by the personal desktop.

See [AGENTS.md](AGENTS.md) for fixed requirements, [ROADMAP.md](ROADMAP.md) for the approved implementation stages and settings scope, [AUDIT.md](AUDIT.md) for the historical audit, and [PROGRESS.md](PROGRESS.md) for actual implementation and verification checkpoints. Previous implementation: https://github.com/Eillcon/old_configs.

Status: desktop-only CachyOS refactor; original personal shell retained. Selected Impasto interface integration is a separate upcoming task. Historical Arch provisioning stages in PROGRESS.md and ROADMAP.md are superseded on this branch.
