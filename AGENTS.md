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

- Themes must be full visual profiles, not only palettes: a theme can change the wallpaper, colours, fonts, icons, geometry (shape, borders, spacing), surfaces, effects, motion and, where implemented, component appearance/layout (e.g. a pixel-art/8-bit dock). Use shared theme data plus explicit per-theme component styles so switching a theme does not require editing application logic. Preserve selected functionality and bindings across themes. Wallpaper/palette extraction alone does not infer a visual style; custom styles are explicit choices. App adapters apply supported settings; native-app limitations are documented. Design the Stage 6/7 foundation for this but do not implement deferred Stage 8 components early.

- Each theme must support its own terminal/shell colour palette (including ANSI colours and Starship prompt accents) and independently selected Fastfetch artwork/logo. Both inherit from presets, support per-theme overrides and fallback, follow the active theme automatically, and are editable through the future appearance GUI. Keep assets portable in the repository and deploy through the existing validated theme/Chezmoi pipeline; preserve shell functionality and support a text-logo fallback for unsupported image rendering.

## Working method
Record decisions and progress in the repository. Verify requirements against actual behaviour before declaring completion. Test installation on a clean supported system. Do not claim unperformed tests. Do not repeatedly ask for already established requirements. Prefer concrete actions and report blockers.

- Appearance presets are reusable named profiles; themes inherit a preset and override individual tokens. Preserve a single validated resolver and transactional deployment. Future GUI edits source profiles, not generated files; reset removes the override. No automatic Git push from GUI.

## Mandatory theme integration

Every new or modified desktop UI must use the active theme and component style tokens for colours, typography, spacing, radii, borders, opacity and motion. Reuse shared themed controls; do not introduce stock Qt styling or hardcoded visual values when theme tokens exist. Verify live theme switching and visual consistency before marking a feature complete. Preserve original Impasto interaction and geometry where requested. This applies to capture overlays, notifications, menus, settings and all future UI.
