# Desktop Design Requirements

**Confirmed design specification | 15 December 2026**

## 1. Mission and governing principles

Build a personal, minimal Arch-based desktop, initially in the existing Arch VM and ultimately on physical hardware. Retain the performance advantages of CachyOS packages/kernel where appropriate. This is not a distribution for public release. The desktop must be fully functional, visually coherent, responsive and reproducible, with functionality available on demand rather than permanently occupying space.

Priority order when requirements conflict: reliability, performance, workflow efficiency, maintainability, visual consistency, feature completeness. All remain design objectives; do not silently discard confirmed functionality. Security and correctness are non-negotiable.

- Use a unified custom shell with established system backends. Evaluate frameworks before committing; Quickshell is a candidate, not a requirement. Preserve working components where practical, including the existing compositor and theme engine.
- Minimise packages, dependencies, resident processes, CPU/GPU usage, RAM/VRAM, storage and wakeups. Justify every direct dependency against alternatives and actual functionality used. Avoid installing a large application to use a trivial fraction of its features. Prefer small existing packages and shared libraries to unnecessary reinvention.
- Prefer a consistent language stack for custom code; do not rewrite working native components merely for language uniformity. Avoid unnecessary runtimes.
- Configuration files are the primary customisation interface. Provide graphical editors for the explicitly requested workflows, not a GUI for every possible setting. Do not build generic public-distribution abstractions, exhaustive preference matrices or support for hypothetical users.
- Make personal changes straightforward to edit, validate, apply, track and push to the configuration repository, and retrieve on another machine. Do not automatically publish changes or secrets.
- Requirements below describe desired behaviour; backend-specific capabilities must be verified. Minor implementation decisions may be made autonomously and documented; significant architectural changes require approval.

## 2. Panel and common interaction

- Minimal top panel, pill-based visual grouping; retain date/time, Wi-Fi, Bluetooth, graphical volume bar and system tray. Remove Apps text (optional launcher icon), theme name and redundant dedicated power/system buttons. Active window title optional. Hide panel during fullscreen applications and games.
- Date/time left, workspaces centered, activity indicators, tray, quick settings and notifications right, in separate floating groups. Launcher icon and window title hidden by default.
- Ten configured workspaces, accessible with Super+1–9/0 and Alt+1–9/0; default four visible workspace pills; active pill elongated in theme accent; distinguish occupied and empty. Additional workspaces appear dynamically. Configurable indicators may combine numbers, icons and names, with pills as default.
- Network and Bluetooth indicators distinguish connected, disconnected and disabled; open device/network selection. Volume scroll adjusts output; expose input/output selection and mute/microphone status. Tray supports application icons; collapsible tray is an optional design candidate.
- Date/time opens calendar. Provide contextual media, notification centre, CPU/RAM/GPU/VRAM/temperature/storage, clipboard, capture, laptop battery and keyboard-layout information through popups or dedicated widgets, not permanent clutter.
- Quick settings contain network, Bluetooth, audio and supported display controls only. Themes, notifications, tools and power remain separate; power actions are accessible through the launcher. Popups dismiss through Escape or outside click, without visible close buttons.
- Escape closes active widget; outside click dismisses; relevant element automatically focused. Full keyboard and mouse operation. Avoid unnecessary confirmations for reversible actions; safeguard destructive operations. Consistent popup placement, spacing, typography and animations.
- Configure widget visibility, placement, order, actions, panel position/height/width, padding, icon/font sizes, popup appearance, animation type/duration, transparency, blur, fullscreen/auto-hide, contextual visibility and multi-monitor behaviour in files. Disable unused modules and their processing.

## 3. Workspaces and window management

- Hybrid allocation: permanent workspaces plus dynamically created temporary ones. Preserve the four-pill default and distinguish occupancy.
- Separate shortcuts for workspace-grid overview and current-workspace window overview. Keyboard and mouse selection, switching and moving windows.
- Independently selectable window layouts per workspace; expose supported tiling/floating arrangements without replacing compositor capabilities unnecessarily.
- Workspace presets: manual definitions, save current arrangement and automatic session restoration. Restore supported applications, workspace assignments and layout; do not promise recovery of unsaved application state or terminate applications silently.
- Configurable workspace indicator combinations and smooth lightweight transitions. Preserve per-monitor behaviour and validate compositor support for restoration and layout changes.

## 4. Universal launcher and search

- Command-palette-only interface, clean and responsive. No close button; Escape and outside click dismiss. Search focused on open. First Tab from initial search moves to power actions; ensure results remain readily keyboard accessible.
- Hybrid universal search and explicit category prefixes. Adaptive ranking by relevance, frequency and recency; local ranking data with reset controls. Lightweight indexing restricted to selected directories, excluding sensitive or unnecessary paths.
- Search applications, files, projects, settings, system actions, calculator/unit conversion, symbols, clipboard, shortcuts, workspace presets, games, web actions, shell commands and timers. Context-sensitive result actions and user-defined actions. Show assigned shortcuts alongside actions. Avoid executing shell commands merely by typing a query.
- Advanced clipboard history: searchable text and images, pinning and sensitive-content exclusions; session-only history, not persistent across reboot. Provide deletion and clearing; do not store credentials deliberately.
- Power actions include shutdown, restart, logout, sleep and lock. Keep common actions accessible with minimal keystrokes.

## 5. Dynamic Island and notifications

- Idle content configurable; simultaneous activities split into adjacent pills. Expanded interaction through hover, click and keyboard. Configurable fluid animations, speed and disable option.
- Notifications presented through the island, with a persistent searchable history, configurable retention and exclusions. DND manual, scheduled and profile-controlled. Hide island activity during fullscreen.
- Support contextual media, volume, microphone, brightness, Pomodoro, file transfers, screenshots, recording, controller/USB, updates, battery, notifications and privacy events where available. Reuse one notification backend; avoid duplicate alerts.
- Event-driven state; suspend hidden rendering. Ensure hidden fullscreen indicators do not disable underlying privacy monitoring or recording controls.

## 6. Media and audio

- Support all compatible media players, automatically select active player and permit manual switching. Artwork, metadata, playback controls; synced lyrics with static fallback. Optional artwork-derived colours confined to the media presentation and governed by theme rules. Queue/shuffle/repeat where exposed.
- Integrated quick and expanded per-application mixer. Input/output device selection, mute, volume, automatic remembered routing with configurable switching.
- Advanced individually toggleable processing: graphic and parametric EQ, AutoEQ, compressor, limiter, noise suppression, noise gate and stereo balance. Profiles manual, per-device, per-app and linked to functional profiles. Configurable per-device volume limits.
- Reuse shared audio infrastructure (PipeWire/WirePlumber candidates) and media interfaces (MPRIS). Avoid duplicate audio servers. Allow bypass for gaming/music production; test latency and routing. Lyrics provider and DSP backend remain to be selected.

## 7. Theme engine and visual customisation

- Strict central theme source, no independent app-specific aesthetic overrides except explicit login/lock-screen overrides. Shared colours, accents, typography, icons, cursor, geometry, spacing, borders, rounding, shadows, transparency, blur, animations, panel/widgets, windows and wallpapers. No hardcoded theme-specific widget colours.
- Cover all supported applications, including GTK, Qt, terminals, editors, browsers, desktop and login/lock screens. Generate native application configurations from central definitions; document unsupported properties and required restarts. Avoid fragile hacks and duplicate sources of truth.
- Centred scrollable visual theme picker inspired by 43pr dotfiles: wallpaper/palette previews, keyboard/mouse navigation, smooth scrolling, add/remove/edit themes. No permanent theme name on panel.
- Hybrid wallpaper colour extraction: manual, accent-only and full palette; lock individual colours. Preview changes before applying; support revert. Contrast warnings with suggested corrections, not forced palette replacement.
- Independent theme profiles with optional functional-profile links; optional time/sunrise/sunset/profile switching. Static and animated wallpapers, collections, rotation and per-monitor selection. Suspend expensive wallpaper rendering during gaming where configured.
- Developer-oriented visual editor: all theme categories, live previews, import/export, reset and raw configuration editing. Configuration files remain authoritative; generate on change rather than through unnecessary permanent services.
- Login and lock screens themed, with explicit overrides permitted; authentication and secure locking must use trusted mechanisms.

## 8. Capture, recording and privacy

- Unified capture overlay plus direct shortcuts. Screenshot region/window/display where supported; automatically copy and save, with island preview. Saved-capture gallery; no duplicate permanent image database.
- Advanced annotation: arrows, shapes, freehand, text, highlighting, crop, numbered markers, blur, permanent opaque redaction and undo/redo. Ensure exported redactions cannot be reversed.
- Local on-demand OCR: selectable languages, editable preview, searchable extracted text and copy. Advanced colour picker: magnifier, multiple formats, history and theme editor integration.
- Advanced recording: area, FPS, audio sources, hardware/software encoding, format, cursor, quality and pause/resume where supported. Prefer shared capture backend with replay; no continuous recording except explicitly enabled replay.
- Active privacy monitoring of camera, microphone and screen capture with application identity where exposed. Hide privacy indicators during fullscreen as selected, but continue monitoring. Local processing by default; verify Wayland portals, compositor and encoder support.

## 9. Functional profiles and automation

- Base profile plus stackable temporary modifiers. Initially General only; create other profiles manually. Manual and automatic activation. Retain selected base profile until explicitly changed; temporary modifiers remove their own effects on expiry without overwriting unrelated changes.
- Configurable conflict priorities, with explicit manual overrides taking precedence. Profiles may control compositor effects, panel, notifications, audio, display, workspace, applications, theme, recording, input and power settings.
- Advanced visual automation editor plus raw configuration: trigger/condition/action rules, multiple conditions, priorities, delays, cooldowns and reversible actions. Triggers include application launch/close, devices, time, sunrise/sunset, battery, workspace, timer, network, idle and shortcuts.
- Custom commands allowed, non-root by default. Scoped authorisation for privileged operations. Searchable execution history, errors and manual rule testing. No silent termination of applications or loss of unsaved work.
- Basic standalone configurable Pomodoro timer, with contextual notification/island display; no requirement for elaborate productivity analytics.

## 10. Gaming integration

- Unified launcher search and dedicated visual game library. Automatically discover supported providers (Steam, Lutris, Heroic, Faugus and others where installed), with manual additions and custom scripts. Delegate launching and compatibility management to existing providers; do not duplicate downloads or prefixes.
- Automatically activate temporary gaming modifier while a game runs and remove it after exit. Individually configurable global/per-game optimisations: supported GameMode requests, compositor effects, animated wallpaper suspension, DND, VRR, refresh rate, audio routing, idle inhibition, overlay and explicitly selected background tasks. No unsafe overclocking/power changes or anti-cheat bypasses.
- Toggleable performance overlay with minimal, detailed, benchmark and custom presets. Configurable FPS, frametime, 1% lows, CPU/GPU, RAM/VRAM, temperatures, power, position, appearance, FPS limits and logging where supported. MangoHud is a candidate.
- Instant replay automatically enabled during gameplay, with manual controls and configurable duration, quality, audio sources, destination and RAM/disk buffer selection where supported. Prefer hardware encoding; share capture backend. Stop when gaming ends. Measure overhead separately. GPU Screen Recorder is a candidate.
- Controller connection/battery indicators and testing: buttons, sticks, triggers, deadzone visualisation and vibration where supported. Avoid independent controller remapping that conflicts with Steam Input.
- Advanced per-game configuration inheriting global defaults: launch args, environment, scripts, supported runner selection, performance, display, audio, recording, workspace, pre/post actions and input preferences. Store readable version-controlled definitions.

### 10.1 Desktop controller visualisation

Preserve the original background overlay requirement separately from the testing interface. Minimal transparent PS5 DualSense outline in theme accent; buttons illuminate, sticks and triggers reflect live input. Automatically appear/disappear on wired or Bluetooth connection/disconnection. Behind all windows, never over games, never intercept input. Configure position, scale, opacity, line thickness, illumination and animation. Suspend rendering when hidden/fullscreen. Inspect existing implementation before replacing it; background-layer widget is a candidate.

## 11. Phone integration

- Prioritise iPhone while retaining Android support. One primary lightweight backend; evaluate KDE Connect first, not a mandated package. Automatically connect paired devices where OS permits; conditional panel indicator when connected/transferring.
- Manual clipboard send/receive. Advanced file/link transfers, multiple files, progress, history and configurable destinations; island notification and open/copy/move/delete actions. Integrate outgoing transfers with file manager/launcher where practical.
- Advanced remote controls: media, mouse, keyboard and presentations. Filter phone notifications by application and DND where supported. Battery/connection information where exposed.
- Local network by default, explicit pairing and independent permissions; no automatic internet remote access. iOS background, clipboard and notification restrictions are material; do not promise iMessage, calls or seamless universal clipboard. Document unavailable capabilities rather than adding redundant backends without approval.

## 12. System maintenance and recovery

- Advanced package management: search/install/remove/update, dependency inspection, explicit packages, orphans, history, manifests, caches, version/size/source/licence/description. Support configured Arch/CachyOS repositories, AUR and Flatpak only if installed. Reuse native managers; no duplicate database.
- Configurable scheduled system updates with safeguards: full upgrades only, review relevant notices, pre-update snapshots, avoid gaming/critical work, handle failures and notify. AUR build-file review and explicit authorisation where required; never bypass security prompts. Do not silently reboot.
- Storage analysis of large files/directories, caches, shader caches, prefixes, snapshots and duplicates. Manual cleanup with preview, estimated recoverable space and confirmation; never automatically delete valuable caches or prefixes.
- Adaptive monitoring: low-frequency background metrics, faster when visible. Advanced diagnostics: hardware, CPU/GPU/RAM, temperatures/frequencies/power, SMART/NVMe, filesystem, systemd services, startup, searchable journal/kernel logs, processes, networking, drivers and laptop battery. Reuse existing tools and on-demand scans.
- Three recovery levels: Git/chezmoi configuration restoration; Btrfs system snapshots; external backups and reconstruction. Snapshots are not backups.
- Manual, scheduled and pre-update Btrfs snapshots with configurable retention. Verify subvolume/bootloader layout and rollback procedure; Snapper is a candidate.
- Selective configuration rollback: complete, component and file-level restoration with diff previews. Manual Git commits plus automatic local recovery checkpoints. Preserve uncommitted work and never automatically push. TTY recovery utility and minimal fallback desktop session, independently accessible if shell fails.
- Optional integrated external backup management with configurable destinations. Full desktop reconstruction scripts, package manifests and hardware-specific handling; idempotent, non-destructive by default. Separate personal files, secrets, caches, binaries, game installations and machine identifiers from portable configuration.

## 13. Keyboard shortcuts and navigation

- Primary desktop modifier intentionally unassigned; final keymap requires approval. HJKL directional navigation. Central shortcut definitions generate compositor/shell bindings and searchable reference.
- Direct shortcuts plus optional modal controls; simultaneous chords and sequential bindings. Advanced contextual bindings for global, application, workspace and functional-profile contexts. Gaming permits only explicitly whitelisted desktop shortcuts.
- Advanced visual shortcut editor with key recording, conflict detection, multiple bindings, reset, custom commands, import/export and raw editing. Reference generated from active definitions; launcher integration and contextual hints.
- Full keyboard and mouse operation with keyboard-first workflows. Visible focus, predictable navigation, Tab/Shift+Tab, directional keys, Enter, Escape, Ctrl+F, Ctrl+A, Space and Home/End where appropriate. Preserve conventional application shortcuts.
- Multiple binding presets including compact/split keyboards; avoid dependence on dedicated function keys, arrows and numpad. Integrated visual physical-key remapping editor backed by suitable existing tooling (XKB/keyd/Kanata candidates). Verify permissions, Wayland support and recovery from invalid remaps. Prefer native compositor shortcuts over redundant input monitoring.

## 14. Terminal and application appearance

- Preserve custom Fastfetch images, custom and animated ASCII art, theme-dependent artwork, consistent typography/colours and lightweight configurable startup displays. Avoid perceptible startup delays; disable expensive art when not needed.
- Keep terminal and shell configuration modular and reproducible; integrate existing preferred applications rather than install duplicates. Theme supported applications from central definitions; independent application projects need not be moved into the Linux repository solely for convenience.

## 15. Configuration and implementation architecture

- Responsibility-based modular organisation integrated with existing chezmoi conventions. Separate system/hardware, package manifests, compositor, shell/shared components, themes, keybindings, profiles, automation, integrations, scripts, tests and docs. Exact directory structure follows repository inspection, not a forced migration.
- Distinguish source definitions, generated native files, machine-specific overrides, runtime state, caches and secrets. GUI changes to portable preferences must update authoritative source or provide an explicit import/reconciliation workflow; avoid changes that are lost on the next chezmoi apply. Validate and preview changes; support safe reload and rollback. Document edit/apply/commit/push/pull workflow.
- Use existing system backends for audio, networking, Bluetooth, packages, system services and compositor. Thin unified frontends; share state, theme, shortcuts, automation and notifications. No separate daemon per feature. Full feature modularity: disabling a feature disables associated processing, not merely its visibility.
- Prefer event-driven IPC, shared queries, lazy loading, caching with invalidation, adaptive polling, hidden-render suspension, minimal disk writes and process spawning. On-demand OCR/annotation/theme generation/storage scans; activity-dependent capture and gaming; scheduled maintenance. Offline startup and core functionality.
- Graceful degradation, module isolation and safe automatic recovery. A missing phone, lyrics provider or game source must not crash the desktop. Validate configuration before applying; preserve known-good recovery path.

## 16. Performance and acceptance

Custom performance policy: achieve the most aggressive resource usage and responsiveness feasible while retaining full confirmed functionality. No fixed numerical ceilings have been approved. Establish measured baselines before setting component budgets; document justified exceptions rather than sacrificing useful functionality to arbitrary limits.

Measure idle system and desktop-specific RAM (avoid double-counting shared pages), CPU, GPU/VRAM, wakeups, process count, disk footprint, startup, launcher/settings latency, theme application latency and gaming FPS/frame pacing/input responsiveness. Compare equivalent workloads and settings, report measurement methodology and distinguish VM from physical results. Measure animated wallpapers, DSP, overlays and replay separately. Prefer lighter alternatives when equivalent; document trade-offs and regressions. Do not invent measurements.

Acceptance requires comprehensive automated core/config tests, integration tests, benchmarks and physical validation. Verify each requirement, theme propagation, keyboard accessibility, repeated use/restart/suspend, module disablement, permissions, secrets, invalid-config recovery, clean reconstruction and gaming overhead. Validate actual rendered UI at normal/narrow sizes and multiple monitors where available. Initial VM development; physical NVIDIA RTX 4060 Ti and 180 Hz display validation before deployment. No migration assumed approved.

## 17. Development roadmap and documentation

1. Foundation: Arch, package management, chezmoi, compositor, services and recovery.
2. Core desktop: theme engine, panel, workspaces, window management and shortcuts.
3. Interaction: launcher, notifications, Dynamic Island, clipboard and quick settings.
4. Customisation: theme/shortcut editors, workspace presets and configuration management.
5. Utilities/media: mixer, media, capture, OCR, annotation, recording and picker.
6. Profiles and automation.
7. Advanced integrations: gaming/replay/controllers, phone and maintenance dashboard.
8. Validation, optimisation, clean installation and documentation.

Test performance and reliability throughout. Maintain architecture, installation, configuration reference, dependency rationale, test results and troubleshooting documentation. Track requirement status and evidence; report blockers, regressions and deviations. Do not mark untested features complete. Minor decisions may be autonomous; ask before architectural changes, substantial dependency additions, destructive changes or migration.

## 18. Open technical decisions and limitations

- Shell framework and consistent custom language stack; inspect existing native theme engine and repository first.
- Primary desktop modifier and exact keymap; final panel geometry and visual layouts.
- MangoWC/Wayland support for layouts, session restoration, contextual shortcuts, remapping, background layers, portals, capture and VRR.
- Audio processing/lyrics, notification and capture backend choices; replay buffer support and NVIDIA hardware encoding.
- Phone backend and actual iOS capabilities; unsupported app theming properties and reload requirements.
- Snapshot/bootloader recovery and fallback session; update schedule, backup destinations and retention values.
- Baseline-derived numerical performance targets and hardware validation.

These are implementation decisions or capability checks, not permission to omit requirements. Where a feature is technically unavailable, document evidence, alternatives and the trade-off, and obtain approval for material scope changes.
