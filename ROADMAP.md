# Linux desktop and settings roadmap

> **CachyOS branch, 2027-01-01:** [CACHYOS_ROADMAP.md](CACHYOS_ROADMAP.md) is the active branch-specific forward plan and approved Impasto feature scope. The earlier Arch/personal-shell roadmap below is preserved as historical reference; do not treat its conflicting implementation sequence or removed features as current work on `cachyos`. Fixed repository, deployment, configuration and verification requirements remain in force as described in the new plan.

Approved by Callum on 2026-12-29. This is the forward implementation plan for the personal `configs` repository. It does not replace the fixed requirements in [AGENTS.md](AGENTS.md), historical decisions in [PROGRESS.md](PROGRESS.md), or earlier approved desktop features. The goal remains a portable, low-overhead, keyboard-driven desktop whose GUI edits the same central configuration sources as the installer.

## Current checkpoint

| Stage | State |
|---|---|
| 1–7 | Earlier checkpoints; see PROGRESS.md for specific acceptance limits. |
| 8–10 | Core desktop and widgets implemented incrementally; not every feature is fully functional or physically verified. |
| 11A | Central settings shell; VM navigation verified. |
| 11B | Active-theme editor; 108/108 VM tests and preview/navigation observed. Apply/persistence, other-theme rendering and full appearance management outstanding. |
| 11C–11J | Batch implementation of selected 11C.0/11C.1, 11D.2/11D.3, 11E, 11F and 11H/I/J prerequisites; host tests passed, VM/runtime gate pending. See PROGRESS.md for exact implemented and outstanding items. |

**Current checkpoint: Stage 11 corrections (VM acceptance pending).** Callum requested combined implementation of as much Stage 11 as possible. The batch adds typed controls, workspace/input settings, shortcut capture/review, search, appearance catalog/wallpaper management and selected system integrations. The next step is VM acceptance and regression fixes; then the remaining display trial adapter and unimplemented roadmap requirements. No feature is accepted merely because its UI exists. Retain the existing Stage 11A–E identifiers; F–J extend Stage 11 rather than rewriting previous checkpoints. Complete each slice and its VM gate before advancing. Do not infer completion from a menu being present.

## Session lifecycle priority (11S)

Before further display work, complete SDDM graphical login, UWSM session selection and cleanup, lock/idle integration, Plymouth boot splash with retained recovery UKI, theme adapters and power lifecycle acceptance. Initial package and session provisioning is not runtime acceptance. Verify logout returns to login and repeated login does not duplicate services. Keep TTY recovery available. Full mouse/keyboard parity and final system acceptance remain required.

### Limine extension (11S)

User-approved migration: native Limine with separate firmware entry, retained systemd-boot recovery, both selected UKIs and Plymouth, committed theme adapter, and explicit bootable Btrfs recovery snapshots. Validate primary/LTS/recovery boots and firmware rollback before changing the default. Physical hardware requires the same reviewed layout and explicit acceptance. See [linux/README.md](linux/README.md#limine-stage-11s-extension-vm-acceptance-pending).

### Unified installation and reconciliation (11S)

User explicitly requested one installer for fresh bootable Arch and existing systems. Use `linux/install.sh` (optional `--pull`) for package/repository plans, boot compatibility, selected profile, Chezmoi, login, system/user services, shell, theme and verification. Preserve legacy BIOS/unknown bootloaders and explicitly defer unsupported migrations; reconcile only recognised generated GRUB menus with validated stock and selected kernel entries. Do not write firmware boot code automatically. VM and physical runtime acceptance remain open.

## Architecture and non-negotiable constraints

- `linux/` owns system/desktop configuration, package mappings and orchestration; `apps/` owns app configuration modules and alternatives; `hardware/` owns reusable machine and device profiles. Use the existing central selection, appearance resolver, shortcut registry, Chezmoi deployment and Mise workflow. Do not introduce another configuration database, desktop shell or parallel theme engine.
- GUI edits validated canonical source files; generated Lua/QML/app files are consumers only. Use one coherent transaction for source and deployed configuration changes with conflict/staleness protection, safe recovery and explicit Apply. Preview must not persist changes. No automated Git commits/pushes from settings.
- Preserve user data, selected app roles, hardware-specific values and existing working defaults until a user applies a change. When features are migrated, compare actual generated behaviour to baseline. Avoid duplicated source values and unnecessary services or polling. Update only affected components where supported; no unnecessary Quickshell restart.
- Every UI inherits shared theme/component tokens and ThemeTooltip; use active normal corner geometry on hover by default, with explicit theme-specific overrides allowed. Hover colours/softness are centrally themed, not widget-specific hardcodes. Preserve island design and mutual exclusion/outside dismissal. Settings must remain operable even under extreme valid theme geometry.
- Real controls only. Hide or explain unavailable features and unsupported hardware instead of displaying fake toggles. Verify official API support for the installed Hyprland/Quickshell versions; keep optional hardware features capability-gated. Use the smallest suitable existing tools. User-owned personal workflow remains the target; no general-purpose distribution scope creep.
- Installer/deployment integration, targeted regression tests, full suite at stage gates, and actual VM interaction evidence are required. Record command/output and any skips or failures in PROGRESS.md; physical-dependent acceptance remains separate. Do not claim unrun tests or execute disruptive actions without explicit approval.

## Stage 11 — implementation order and approved scope

### 11C — Display, workspaces and compositor

#### 11C.0 — Safeguards and reusable settings controls
- Keep stable settings chrome/sidebar, accessible Cancel/Reset/Apply and keyboard dismissal even during extreme padding, sizing, font or opacity previews. Provide safe settings recovery independent of invalid or extreme appearance values without imposing arbitrary limits on the rest of the desktop.
- Establish reusable themed numerical inputs with sliders where useful, toggles, dropdowns, tooltips, field validation, disabled/unavailable state, draft/dirty feedback and layout grouping. Reuse the established theme editor and source transaction rather than making each section invent its own editing system.
- Define typed settings metadata so later search, basic/advanced modes, contextual descriptions, validation and diffs share one setting definition; maintain existing functional UI while adopting it incrementally.
- Implement and test rollback/confirmation machinery before enabling live changes that might make a display inaccessible. Stage 11E later completes cross-domain recovery, diff and targeted refresh.

**Gate:** extreme padding/font preview cannot obstruct recovery controls; cancel restores previous appearance; invalid values are rejected; no source edits on preview; temporary managed app overlays are restored; sidebar remains stable across pages.

#### 11C.1 — Workspace and compositor foundation
- Workspace count, retaining the existing ten-workspace default and existing key semantics initially; consistently drive persistent compositor workspaces, panel labels/dots, overview, keyboard navigation and bounds from the same setting. Preserve windows when reducing count; do not close or silently move them.
- Workspace names and icons; editable workspace layout presets (dwindle, master, scrolling); default layout and cycle; workspace-to-monitor assignment; workspace appearance (dots, numbers, labels, active indicators) via theme/component settings. Indicator selection now uses the active theme/preset panel profile, including preview and reset; functional workspace count, labels, layouts and mappings remain global. Confirm unsaved changes in a compact, scrollable dialog (VM visual gate pending).
- Focus behaviour (focus follows mouse, click to focus, focus cycling); window snapping and resizing (movement, edge behaviour and increments).
- Window rules editor: app matching, workspace assignment, floating/tiled state, sizing and validation of conflicts. Preserve current rule behaviour, avoid applying unverified arbitrary code, distinguish new-window from live-window rule effects.

**Gate:** compare defaults to the current compositor config; verify different supported counts, bindings, overview/panel agreement, per-workspace layouts and focus/move/resize/rules with real windows. Check multi-monitor assignments on capable hardware.

#### 11C.2 — Display editor
- Visual monitor arrangement: drag connected displays to their physical positions using correct logical coordinates, identify outputs, and validate layout overlap.
- Independent supported resolution and refresh rate selection; per-output scaling and rotation.
- Store monitor changes in hardware-specific canonical profiles; preserve explicit machine overrides and safe fallback settings. Use actual connected output capabilities, not invented mode lists.
- Trial live display configuration with time-limited **Keep changes / Revert** confirmation; automatically restore the prior working configuration if not confirmed, if settings closes, on failure or if the control surface becomes unavailable. Persist only confirmed settings. Provide an independent recovery path; do not rely solely on the display being changed.

**Gate:** VM mode/scale changes, cancel, confirmation timeout and persistence, plus disconnected/unsupported mode handling. Multiple physical displays, fractional scaling and rotation need hardware verification.

#### 11C.3 — Display profiles and advanced display features
- Save, select and edit laptop, desktop and docked display profiles; recognise connected monitors and automatically switch to matching profiles. Match stable output identity where available, preserve unmatched fallback, prevent ambiguous or unsafe automatic switching.
- VRR, HDR and colour management, with supported hardware/compositor capability checks and clear limitations. Keep disabled/unavailable features honest; no blanket enablement.
- Night light with configurable colour temperature and schedule. Respect colour-managed/HDR mode interactions and avoid redundant daemons.

**Gate:** profile creation and switching, docking/undocking, manual override, fallback and auto-switch rollback. Verify advanced features on hardware that actually supports them; preserve current VM rendering caveats.

### 11D — Applications, shortcuts and input

#### 11D.1 — Applications
- Default applications: switch installed/alternative app modules via the central role resolver, package manifest and deployment pipeline; retain inactive alternatives. No duplicated defaults, no silent removal of software.
- File associations: select handlers for file types/URL schemes, validate installed capabilities and integrate with role selection without trampling unrelated associations.
- Application autostart: manage apps/services that launch at login; preserve existing required session services and distinguish optional user apps from system services. Honour explicit selection and service ownership.

#### 11D.2 — Shortcut editor
- Searchable shortcut editor with conflict detection, readable chord capture, categories, contextual bindings, resets and validation of reserved/native bindings.
- Expose existing global and contextual shortcuts as active only when implemented; changes to the central registry must update all consumers consistently. Preserve the user's left-hand-friendly workflows.
- Include runtime verification of existing shortcut gaps such as Super+N notification history; do not claim a reserved registry entry is functional.

#### 11D.3 — Input and reusable hardware profiles
- Keyboard layout, repeat rate/delay.
- Mouse/touchpad acceleration, sensitivity, scrolling and gestures.
- Controller testing, mappings and calibration, incorporating previously approved controller battery/testing and gaming integrations.
- Device-specific reusable keyboard, mouse and controller profiles in `hardware/`; detect device capability and avoid writing configuration for absent/unverified devices.

**Gate:** test an alternate app role in all relevant consumers, file association and autostart behaviour, shortcut conflict rejection and actual bindings; verify keyboard/mouse/controller selection and persistence with appropriate devices. No unnecessary install or deployment of inactive modules.

### 11E — Settings interface, persistence and live updates

Complete the cross-domain foundation begun in 11C.0 before adding the larger remaining feature surfaces.

- Universal settings search across categories and individual properties, with direct navigation to matching controls and keyword aliases.
- Basic and advanced modes; common controls first, advanced details available without clutter; do not hide critical recovery functionality.
- Contextual explanations using shared ThemeTooltip, including unavailable hardware, effect scope and reset behaviour.
- Live visual previews in the real shell, differential compositor properties and managed application adapters (implemented; VM gate pending). Distinguish unsupported native app live reloads; cancel/discard restores prior state and temporary app files. Explicit Apply saves without a confirmation prompt and waits internally for pending preview work. Dirty settings must intercept every normal dismissal path and list pending edits across source categories before apply/discard.
- Sliders and exact numerical inputs, shared validation and units/ranges; consistent keyboard access.
- Reset and inheritance controls for individual properties or whole categories. Removing a theme override restores inheritance; system reset uses declared defaults, not arbitrary hardcoded values.
- Safe display confirmation/automatic rollback as implemented in 11C.2, with regression and interrupted-operation recovery.
- Configuration diff viewer showing the exact source settings and consequential deployed changes, including scope and restart/reload requirements, before Apply.
- Source/deployment transaction recovery across interrupted edits; stale revision checks, durable rollback/snapshots, appropriate locking, unified error/status reporting. Theme/appearance runtime data updates now keep the existing Quickshell instance and avoid a wholesale compositor reload; code changes still use a scoped restart and functional native config changes may need compositor reload. Verify process identity and affected-only changes on the VM.

**Gate:** exercise read/preview/edit/reset/diff/apply/cancel/failure/interruption/recovery across representative appearance, display, workspace, application and shortcut settings. Verify no unrelated changes, repeated deployment, fresh VM install and actual live behaviour.

### 11F — Complete appearance and personalisation

Build on Stage 11B, finishing previously approved functionality and the expanded appearance selection.

- Full theme and preset manager: dedicated New theme/New preset actions (independent defaults, no duplication), duplicate, rename, delete; separate horizontally scrollable theme and preset browsers with wallpaper, palette and font cards; persistent named Theme/Preset edit target and separate inheritance selector; direct wallpaper and preset selection for active or inactive themes; edit unused presets independently; edit reusable presets and independent theme overrides; choose inheritance, reset, preview/cancel, validate and apply. Active theme and inherited preset have separate named editing targets; simultaneous drafts validate all affected themes and are committed together. Double-click theme selection and the settings theme picker preserve navigation across shell refresh. Settings stay open on outside clicks and explicit close shortcuts use dirty-draft confirmation. Island-attached wide/tall settings with shared reverse-rounded launcher shape and no outer border or close button, global accent-highlighted dirty actions and keyboard/button profile navigation (VM gate pending). Protect referenced presets/active themes from destructive operations; preserve existing themes and portable assets.
- Visual colour picker: swatches, hex inputs, colour selection, palette extraction from wallpaper, unrestricted valid #RRGGBB colours, including settings; recovery protection applies only to geometry.
- Visual effects editor: blur, refraction, shadows, opacity, animation; separate window, workspace, popup and island animation controls. Expose only genuinely supported effects; do not claim Hyprglass working before physical hardware test.
- Wallpaper profiles: independent wallpapers per theme and monitor, keep wallpaper and palette overrides independent where intended.
- Typography, icons, cursors: theme-wide and component-level styling, selected-app adapters with native limitations documented. Running shell launcher/notification icons use a live installed-theme resolver; server-side Hyprcursor and XCursor changes use the native cursor-manager reload, with GTK settings updated through GSettings. Native app typography/icon reload and private cursor caches remain limited.
- Terminal/Fastfetch editor: per-theme ANSI normal/bright colours, foreground/background, cursor/selection, Starship prompt colours, independent Fastfetch image/logo, inherited fallback including readable text logo, portable assets. Follow active theme automatically and verify selected terminal reload behaviour.
- Login and lock screen designer: editable layout, wallpaper/background, displayed information and theme inheritance using the chosen display manager and lock implementation; preserve authentication and recovery. Earlier login/lock functionality still must be implemented/verified if missing.

**Gate:** create a theme/preset, test inheritance propagation, independent overrides, rename/delete safety, reset, two distinct theme switches, per-monitor wallpaper and app/terminal/Fastfetch output; verify auth/lock/login on VM. Hardware effects require physical tests. Existing F40/ISS/Pantheon appearance remains stable unless deliberately changed.

### 11G — Shell and widget settings

- Visual panel and island editor: rearrange, add and remove modules within supported layouts; preserve the selected default appearance and original island interactions.
- Widget-specific settings: every implemented widget exposes appropriate behaviour and visual settings; per-theme style controls and independent functional settings; no duplicate stores.
- Notification settings: per-app rules, persistent history, expiry and DND; verify actions, notification images where supported, outside dismissal and Super+N.
- Launcher settings: search providers, ranking and result layout; preserve keyboard-first workflow, central application launching and previous universal search requirements.
- Clipboard settings: history size, persistence and exclusions; respect privacy, sensitive items and clear controls.
- Capture settings: save paths, formats, OCR and recording options; validate actual photo/region/window/screen capture, annotation, copy/open-parent, recording/audio, cancellation, cleanup and multiscreen behaviour.
- Media settings: artwork, lyrics and visualiser configuration; preserve active playback when controls close.
- Retain earlier approved widgets/features (calendar, Pomodoro, colour picker, OCR, calculator/symbol picker, shortcut reference, privacy/status indicators, etc.) even if not repeated in this selection. No newly selected dock editor or dynamic-workspace option; existing approved dock-related or workspace functionality is not deleted.

**Gate:** actual widget settings alter real functionality; live theme switching, panel module ordering and persistence; verify launch/capture/clipboard/notification/media interactions and transient mutual exclusion. Fix earlier notification/capture deficiencies rather than merely adding controls.

### 11H — System controls and hardware integration

- Power and battery settings: idle timers, power profiles, suspend behaviour. Repair the nonfunctional power menu actions first; verify action wiring, permissions, confirmation/cancellation and actual logout/suspend/restart/shutdown with explicit user approval and appropriate environment. No automatic power actions during test suites.
- Audio routing and mixer: per-app output routing, input/output selection and volume; preserve active playback. Verify actual device streams instead of displaying placeholder state.
- Equaliser profiles: device-specific audio tuning and presets, reusable in hardware configuration; selected output compatibility and safe switching.
- Network and Bluetooth settings: connection and paired-device management; finish earlier Stage 8J Wi-Fi network selection/connect/disconnect, Bluetooth discovery/pair/connect, audio I/O selection; handle errors and credentials appropriately.
- Privacy controls: microphone, camera, screen-sharing indicators and permissions; accurate active-state and capability-aware controls. Do not imply shell indicators enforce system permissions when backend support is absent.

**Gate:** test real actions on available VM/physical hardware and verify recoverability/disconnect handling; no secrets in Git; permission-requiring changes explicit. No destructive or disruptive test without approval.

### 11I — Performance, system information and maintenance

- Performance settings: gaming mode, performance profiles and resource usage. Retain previous approved gaming overlay, instant replay, unified game search, per-game configuration and controller-related features; keep inactive services lightweight and avoid enabling features globally without consent.
- System information: hardware, kernel, GPU, storage and memory details populated from actual system data.
- Update and maintenance dashboard: package updates, system health checks, dependency and service verification, review changes before privileged transactions; preserve Arch full-upgrade policy and installer safety.
- Configuration snapshots and rollback: restore a working configuration, show scope/intent and validate before applying; integrate with 11E transactional recovery; never silently revert unrelated files or user data.

**Gate:** baseline resource comparison with idle desktop, real system info, update dry-run, reviewed rollback in disposable VM and repeat install/update verification; verify physical GPU/gaming/performance on actual hardware when available.

### 11J — Final integration, outstanding refinements and physical acceptance

Keep all current deferred work visible; this stage is not a feature graveyard. Repair blockers earlier when needed for an intervening stage, but defer the advanced calculator until core desktop work is complete.

- Verify notification island spacing/alignment/padding against Recording-20261229-010449-901.mp4; verify theme inheritance and Super+N history.
- Verify the power menu after repairs in 11H; actual action execution, not just UI.
- Advanced calculator/graphing deferred until core desktop: editable function rows, add/remove/visibility, dynamic domains, 3D, engineering functions, history/export, and live theme styling. Preserve existing basic symbolic calculator, LaTeX and initial 2D plotting.
- Re-test Hyprglass/refraction and Hyprland animation rendering on physical hardware before setting final defaults. VM workaround/glitches are recorded in PROGRESS.md; not resolved.
- Finish all previously approved features and outstanding audit items, whether or not explicitly repeated here (including workflow/functional profiles, phone integration, login/lock, gaming features and all earlier widget behaviours). Reconcile against the existing repository requirements and recorded user decisions, not against an invented new scope.
- End-to-end checks: fresh compatible Arch-based install, laptop/desktop hardware profiles, portable repo assets, selected packages/default apps, Chezmoi/Mise, theme switching and app adapters, shortcuts, feature behaviour, low idle overhead, update/rollback, boot/authentication and physical peripherals. Keep failures and limitations explicit.

## Working checkpoint rules

For each slice: inspect canonical files and current implementation → identify gaps and required packages/services → implement smallest coherent change → run targeted/full regression tests as appropriate → commit code and progress evidence together → provide exact VM pull/check/sync and manual acceptance actions → record user runtime evidence. No later-stage claims until gates are met. Update this roadmap only on confirmed decisions; retain historical progress entries.

The user-selected list is fully represented above. Previously approved requirements remain additive; unselected suggestions from the research menu are not new mandatory work. Nothing in this document alone authorises software installation, power actions or system modifications on the user's primary machine.
