# Project instructions

This is Callum's general personal configuration repository. The repository is the source of truth for requirements, decisions and progress.

## Fixed requirements
- Top-level sibling directories: `linux/`, `apps/`, `hardware/`.
- `linux/` owns kernel, desktop/compositor, shell, system services, package manifest, component selections and installation orchestration.
- `apps/` owns independent application configurations; retain inactive alternatives without installing or deploying them.
- `hardware/` owns reusable device-specific configurations.
- A single Linux installer must reproduce the selected environment on a new laptop or desktop, installing chosen kernels, packages and applications, gathering selected application configs from `apps/`, deploying via Chezmoi and managing development tools via Mise.
- Central package manifest with distribution-specific mappings; central component/application selections. Initially support Arch-based distributions only.
- Avoid duplicate configuration sources. Preserve unrelated software and user data. Repeated installation must update or repair safely.
- No desktop component selections are assumed from the old project. Existing implementation is reference material at Eillcon/old_configs.

## Working method
Record decisions and progress in the repository. Verify requirements against actual behaviour before declaring completion. Test installation on a clean supported system. Do not claim unperformed tests. Do not repeatedly ask for already established requirements. Prefer concrete actions and report blockers.
