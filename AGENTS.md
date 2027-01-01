# Project instructions

This is Callum's general personal configuration repository. The repository is the source of truth for requirements, decisions and progress.

## Fixed requirements
- Top-level sibling directories: `linux/`, `apps/`, `hardware/`.
- `linux/` owns desktop/compositor, shell, desktop services, package manifest, component selections and desktop installation orchestration. CachyOS owns kernels, drivers, repositories, boot configuration, filesystem and OS optimisation; do not provision them.
- `apps/` owns independent application configurations; retain inactive alternatives without installing or deploying them.
- `hardware/` owns reusable device-specific configurations.
- A single desktop installer must reproduce the selected environment on an existing CachyOS laptop, desktop or VM, installing only missing desktop packages and applications, gathering selected application configs from `apps/`, deploying via Chezmoi and managing development tools via Mise. Never remove installed packages, alter boot configuration, or run a full system update.
- Central package manifest with distribution-specific mappings; central component/application selections. Target CachyOS.
- Avoid duplicate configuration sources. Preserve unrelated software and user data. Repeated installation must update or repair safely.
- No desktop component selections are assumed from the old project. Existing implementation is reference material at Eillcon/old_configs.

- Themes must be full visual profiles, not only palettes: a theme can change the wallpaper, colours, fonts, icons, geometry (shape, borders, spacing), surfaces, effects, motion and, where implemented, component appearance/layout (e.g. a pixel-art/8-bit dock). Use shared theme data plus explicit per-theme component styles so switching a theme does not require editing application logic. Preserve selected functionality and bindings across themes. Wallpaper/palette extraction alone does not infer a visual style; custom styles are explicit choices. App adapters apply supported settings; native-app limitations are documented. Design the Stage 6/7 foundation for this but do not implement deferred Stage 8 components early.

- Each theme must support its own terminal/shell colour palette (including ANSI colours and Starship prompt accents) and independently selected Fastfetch artwork/logo. Both inherit from presets, support per-theme overrides and fallback, follow the active theme automatically, and are editable through the future appearance GUI. Keep assets portable in the repository and deploy through the existing validated theme/Chezmoi pipeline; preserve shell functionality and support a text-logo fallback for unsupported image rendering.

## Working method
Record decisions and progress in the repository. Verify requirements against actual behaviour before declaring completion. Test installation on a clean CachyOS system. Do not claim unperformed tests. Do not repeatedly ask for already established requirements. Prefer concrete actions and report blockers.

- Appearance presets are reusable named profiles; themes inherit a preset and override individual tokens. Preserve a single validated resolver and transactional deployment. Future GUI edits source profiles, not generated files; reset removes the override. No automatic Git push from GUI.

## Mandatory theme integration

Every new or modified desktop UI must use the active theme and component style tokens for colours, typography, spacing, radii, borders, opacity and motion. Reuse shared themed controls; do not introduce stock Qt styling or hardcoded visual values when theme tokens exist. Verify live theme switching and visual consistency before marking a feature complete. Preserve original Impasto interaction and geometry where requested. This applies to capture overlays, notifications, menus, settings and all future UI.

## Mandatory application defaults integration

- `linux/selections.toml` is the master source for default application roles (browser, editor, terminal, shell, file_manager). Explicit hardware profile overrides are resolved centrally. Application modules define executable commands and terminal requirements.
- All current and future features that launch a default application must use the resolved role, never hardcode a specific application or use an unrelated system default. In Quickshell use `Settings.launchArgv[role]` with additional arguments appended as separate argv elements; in Hyprland use generated `programs.lua` role commands. Shell consumers must use generated role values. Do not duplicate defaults in feature files.
- This applies to shortcuts, launchers, notifications, capture results, links, file and directory opening, menus, settings and future integrations. Explicit specialist tools (e.g. screenshot annotation) are distinct from general default application roles; introduce a central role if user-selectable.
- Verify role changes with an alternative compatible application before declaring an integration complete. Keep capture notification clicks opening the saved item's parent directory through the selected file manager, without redundant buttons.

## Mandatory deployment integration at every checkpoint

- Every change must be deployable through the existing Chezmoi pipeline and installable from a fresh supported system through linux/install.sh. Check deploy.toml mappings, generated targets, linux/packages.toml, required services, permissions and centrally resolved selections before handing over each commit checkpoint. Update affected files in the same checkpoint; do not require manual installation or configuration as a substitute.
- Verify the installer and deployment consume the changed sources and dependencies. Avoid redundant changes to install.sh when its existing manifest-driven implementation already covers the feature. Report any unverified runtime behaviour or missing integration explicitly.
- Provide exact VM update/test commands and expected results after every checkpoint. Use targeted checks for small changes and the full suite for structural changes and stage completion.

- All hover backgrounds use the resolved theme `colors.surfaceHover` token, including icon controls and capture segments; do not substitute border colours. All tooltips use the shared ThemeTooltip component with resolved appearance, never stock Qt tooltips. Audit existing controls for exceptions.

### Transient desktop surfaces
User-opened notification history, launchers, connectivity menus and other transient panels must minimize on outside clicks without deleting their state. Settings is an explicit exception: keep it open on outside clicks; Super+I, focused Escape, Super+Q and Alt+Q request close with unsaved-change confirmation. Use the shared LayerSurface dismissOnOutside/outsideDismissed contract for separate windows, or HyprlandFocusGrab and an outside-content handler for embedded panel content. Do not grab focus for unsolicited notification toasts or active screen recordings. Preserve Escape and explicit toggle behavior.

- System menus and settings (notifications, Wi-Fi, Bluetooth, audio, tray and future controls) inherit the island appearance, including opacity, colours, typography, spacing, motion and compositor blur. Use the shared panel surface for embedded menus or equivalent themed layer surfaces; keep floating corners at the theme radius and maintain a gap from the island. Do not introduce independent default surface styles.

- Transient operations are mutually exclusive: opening a new menu, settings panel, launcher or other interactive overlay closes the previous one without destroying its underlying state. Panel features must use the centralized closeOperations entry point; extend it for new connectivity panels and coordinate separate shell surfaces with it. Active recording and playback are not stopped by closing their controls.

## Deferred rendering verification

- Re-test Hyprglass and Hyprland animations on physical hardware before finalising defaults. VM testing showed glitches with both enabled, some glitches with native blur and animations, and much better rendering with both disabled. The VM-specific animation workaround was reverted after worsening rendering. Do not treat the underlying issue as resolved.
- Stage 8J: finish Wi-Fi network selection/connect/disconnect, Bluetooth discovery/pairing/connection, audio input/output selection, shared popup styling and animations, mutual exclusion and outside dismissal. Use original Impasto as reference. This is retained as an outstanding requirement within Stage 11H; see ROADMAP.md for the current next slice.

## Approved settings roadmap

[ROADMAP.md](ROADMAP.md) is the authoritative forward implementation sequence and complete approved settings scope as of 2026-12-29. Preserve all earlier approved requirements, decisions and outstanding gates; do not remove features simply because they are not repeated in the settings selection. PROGRESS.md records the actual state and evidence. Stage 11A/B checkpoints remain historical; follow the expanded Stage 11C–J slices and dependency gates. Current checkpoint: combined Stage 11 implementation at Callum's request; verify the VM acceptance gate and fix regressions before additional functionality. See PROGRESS.md for the implemented subset and ROADMAP.md for remaining approved scope. Never enable unsafe display changes before independent rollback/confirmation works. Maintain settings recovery controls despite extreme theme values. No fake controls or unnecessary dependencies; all sections share canonical validated configuration sources and deployment.

## Current branch direction

On `impasto`, the prior custom OS-provisioning milestones are historical only. Keep the original personal desktop layout, with the approved Impasto menus to be integrated from the reference directory; do not run its setup or activate its dock.
