# CachyOS / Impasto stripping roadmap

Approved scope: Callum, 2027-01-01. Branch: `cachyos`. Status: **planning; not implemented**.
Baseline: imported upstream Impasto commit `311b808afaef4f5eb729fbbd4df8ed7e1db77bdb`, tree `a5183d76b29648fb754d73401d74b20cf9183b20`, import commit `143b79af0cf71fb9818b7b50c8529a48052c942f`.

This is the branch-specific forward plan. The former Arch/personal-shell roadmap is retained as historical reference in [ROADMAP.md](ROADMAP.md). The fixed repository layout, canonical application roles, theme data, safe deployment, recovery and verification requirements in [AGENTS.md](AGENTS.md) remain binding except where the approved CachyOS ownership and feature scope explicitly supersede the old roadmap. Do not migrate old features that are on the removal list.

## Approved feature scope (complete)

### Retain — desktop
- Dynamic island
- Application launcher
- Workspace indicator
- Workspace overview
- System tray
- Notifications and history
- Dock
- Clipboard history
- Screenshot and recording
- Lock screen
- Power menu
- Keyboard shortcuts

### Retain — system controls
- Wi-Fi and Bluetooth
- Audio and microphone controls
- Media playback controls
- Monitor arrangement and resolution
- Brightness and night light
- Battery and power profiles
- System statistics
- Settings menu
- Package manager interface
- Facial recognition
- Printing integration
- Hyprland plugins

### Retain — appearance and utilities
- Theme and wallpaper selection
- Live theme previews
- Theme customisation
- Blur and transparency
- Animations
- Custom terminal theming
- Audio spectrum visualisers
- Calendar
- Timer
- Synced song lyrics
- Song recognition

### Remove — 15 approved features
- Animated wallpapers
- Desktop widgets
- Games
- Virtual pet
- Notes and sticky notes
- Kanban task board
- Screen-time tracking
- Virtual machine manager
- Development server manager
- Stock market tracking
- GitHub contribution widget
- Claude and Codex usage widgets
- Weather
- Camera effects and gestures
- On-screen keyboard

Removing means remove the feature's routes, controls, shortcuts, settings, IPC commands, dedicated components, services, backend scripts and exclusive dependencies where proven unused, not just hide its button. Preserve user data and unrelated installed applications. Do not remove shared functionality or packages required by any retained feature, CachyOS, or independent app configurations. Remove widget-only presentations of retained features, not their services or remaining island/panel controls. Keep original attribution and GPL-3.0 licence.

## Ownership and performance model

- CachyOS owns kernel/repositories, bootloader, initramfs, recovery, drivers and OS tuning; do not provision or rewrite these from the desktop installer by default.
- The imported Impasto shell is the desktop basis, not a second concurrently running shell. Keep the former personal shell and its configuration available as reference/recovery while migrating. Do not merge into main before acceptance.
- Preserve existing `linux/`, `apps/`, `hardware/` separation, central package manifest, application-role selection, shortcuts and single canonical theme/preset resolver. Chezmoi remains the deployment pipeline; integrate the retained components into `linux/install.sh` and `cpull` rather than retaining two installers.
- Retention does not imply persistent loading. Calendar, package manager, song recognition, spectrum and lyrics should be demand/subscriber driven where possible. System statistics remain available; sample on demand or retain only bounded history if the user-visible history requires it. Preserve timer accuracy and notification when menus close; preserve notifications, clipboard and media controls as background features.
- Retain facial recognition separately from webcam effects and gestures. Keep necessary PAM/face-recognition utilities and IR-camera detection; no virtual-camera setup or effects process unless independently needed by an explicitly retained feature. Password login/lock remains functional with no camera, failed face authentication, or unavailable hardware.
- Keep printing capability and configure only when needed; prefer socket activation for CUPS and avoid unconditional discovery services unless required. Do not delete printing services or packages independently installed by the user.
- Retain both Impasto upstream plugins (dynamic-cursors and hyprglass) as selectable capability; build only against a compatible installed Hyprland version. Do not force activation in VM or unsupported hardware. Preserve non-plugin fallback; verify both on physical hardware before final defaults.
- Retain static wallpapers, appearance previews and palette updates. Remove animated wallpaper playback, mpvpaper-only dependencies and animation-specific options, not animation throughout desktop UI or unrelated MPV.
- Retain Cava/spectrum visualisation in the island/media UI even after deleting desktop widgets; run sampling only with a visible subscriber and meaningful playback. Retain synced lyrics in media/lock UI (respect user settings); do not fetch lyrics or poll playback with no active subscriber. Song recognition remains explicit user action.
- Keep calendar and timer in retained UI, and package manager interface with explicit confirmation for changes; keep read-only queries separate from privilege-bearing operations. Do not undermine authentication or broaden privileged access for convenience.

## Source audit and dependency map

Paths below are relative to `linux/impasto/home/.config/quickshell/` unless otherwise noted. They are implementation starting points, not permission to delete blindly.

| Slice | Primary source starting points | Required dependency check |
|---|---|---|
| Startup and expensive background activity | `shell.qml`, `services/ScreenTimeService.qml`, `scripts/screentime.py`, `services/VmService.qml`, `scripts/vms.py`, `services/StatsService.qml` | Remove screen-time/VM startup touches and references in island, settings, module/activity registries; keep stats with measured subscriber/history policy. |
| Desktop widgets/notes/decks/tasks | `desktop/`, `deck/`, `services/DesktopService.qml`, `DeckService.qml`, `NotesService.qml`, `TasksService.qml` (latter three under services), corresponding cards, settings and routes | Remove per-monitor widget/deck surfaces. Trace shared visual components, monitor geometry, spectrum, lyrics, calendar and timer before deleting. |
| Games/pet and informational extras | `services/GamesService.qml`, `PetService.qml`, `MarketsService.qml`, `GithubService.qml`, `ClaudeService.qml`, `CodexService.qml`, `WeatherService.qml`, relevant scripts, modules and panels | Remove catalog entries, eager bindings and subscriptions; keep application launcher/search and unrelated CLI tools. |
| Development servers | `services/ServersService.qml`, `scripts/servers.py`, `bar/island/ServersPanel.qml` | Remove management interface only, not users' development environments. |
| Camera effects / OSK | `services/CameraService.qml`, `scripts/camera.py`, `bar/island/CameraPanel.qml`, `osk/`, `services/OskService.qml` | Retain FaceService, privacy indicators and password authentication. Audit uinput rules/module and ydotool before removing; verify no other consumer. |
| Wallpaper | `services/WallpaperService.qml`, `scripts/theme_manager.py`, appearance panel/settings and installer package files | Remove animated-only paths while preserving static wallpaper, palette, live previews, monitor handling and unrelated media tools. |
| Shared registries | `qmldir`, `Commands.qml`, `shell.qml`, `services/ModuleService.qml`, `ControlsService.qml`, `SettingsService.qml`, `ShortcutService.qml`, `bar/widgets/DynamicIsland.qml`, `settings/`, Hyprland keybinds | Remove all dead IDs, IPC and bindings; sanitise obsolete saved keys/layouts without discarding retained user preferences. |
| Installation | `linux/impasto/setup`, `linux/impasto/packages/{pacman,aur}.txt` and `linux/impasto/system/` (repo-relative), existing `linux/install.sh`, package and deployment manifests | Map retained dependencies to canonical package and component selections. Do not automatically run the upstream full installer. |

## Implementation stages and acceptance gates

### C0 — Baseline (VM pending)
- Verify bare CachyOS first, record kernel/bootloader, enabled units, packages and RAM/CPU; snapshot.
- Compare stock Impasto and later stripped build on the same VM, resolution, wallpaper, session and resource allocation. Record exact installation options. Stock measurement may use a separate snapshot and must not contaminate the clean base.
- Capture idle measurements after two minutes without open applications, then repeat three times after clean login. Use MemAvailable-derived system used memory, PSS of shell and its descendants, idle CPU and process/unit inventory, and note rendering/graphics mode.
- Gate: base boots and accesses TTY; desktop baseline recorded or explicitly marked missing with reason. No estimated resource savings reported as measured.

### C1 — Remove persistent overhead
- Remove screen-time tracker and VM manager startup probes, active-VM island indicators and their features; remove weather, markets, GitHub, Claude/Codex and server monitoring subscriptions and bindings.
- Refactor statistics to preserve requested functionality without unnecessary permanent polling (bounded sampling/history where genuinely needed).
- Keep session sleep inhibitors, lock state, accessibility of authentication, notification daemon, tray and clipboard watchers intact.
- Gate: no removed process or timer starts at login, no stale QML references, stats and retained services remain operational. Compare to C0.

### C2 — Remove UI-only features and unused surfaces
- Remove desktop widgets, notes/deck, task board, games, pet and OSK; remove associated settings, hotkeys and IPC. Remove animated-wallpaper and camera-effects presentation and exclusive backend functionality.
- Keep spectrum, lyrics, timer, calendar and media controls on the island/control centre and lock where relevant. Retain capture surfaces until an alternative is proven not to flash or break capture.
- Gate: no removed feature appears in launcher actions, menus, key help, settings, registry or IPC; old settings referencing removed IDs are safely ignored/migrated; no broken imports; retained UI and keyboard/mouse interactions work.

### C3 — Dependency and security boundaries; build minimal install
- Classify each package entry as mandatory desktop, retained optional/hardware feature, hardware/VM, personal app, unused, or CachyOS-owned. Audit transitive/external executable references before removal; use canonical manifest and Chezmoi, not competing upstream lists.
- Preserve optional retained plugins, face support, printing, spectrum, lyrics, recognition and package management. Skip virtual-camera DKMS configuration and OSK-only privileged configuration when confirmed unused.
- No default modifications to bootloader, initramfs, OS tuning, kernel packages or CachyOS repositories. Do not enable duplicate session services or install unnecessary bundled apps. Use narrow privilege boundaries for administrative actions; preserve TTY recovery and password fallback.
- Integrate a clean desktop-free CachyOS path into `linux/install.sh` and sync, without breaking existing configuration source layout. Upstream installer remains reference until its role is explicitly replaced.
- Gate: dry-run/plan matches package and service selections; fresh-install and repeated invocation verified in VM; stock recovery and updates work; no installers run on the user's actual computer without instruction.

### C4 — Bring over personal configurations
- Integrate central selections (Foot, Yazi, Zed, selected browser, Zsh, Starship), shortcuts, F40/ISS/Pantheon themes and presets, live previews, reset/inheritance and terminal colours. Keep Impasto interaction and geometry until user requests a specific change.
- Use existing validated theme resolver and app-role adapters instead of two competing settings/palette stores; ensure dynamic island and all retained settings respect shared tokens and live updates. Preserve committed versus preview distinction including login theme if retained.
- Gate: test theme switch/preview/apply/reset, alternate default app, shortcuts and notifications/capture file opening; no conflicting configuration or unintended system changes.

### C5 — Optimise and verify retained features
- Measure per-service/PSS and CPU; make optional panels/subscribers on-demand, avoid background work when inactive, keep responsiveness and accurate timer/notification delivery. Investigate duplicate processes, Qt/GL surface memory and wallpaper without sacrificing intended blur/animations.
- Physical hardware gate for plugins, graphics effects, face authentication, printing, physical audio/display, power and brightness. VM checks must not be reported as hardware verification or absence of rendering glitches.
- Verify complete retained-feature matrix from approved scope (including lyrics, song recognition, package manager, facial recognition and printing); unavailable hardware features must show valid fallback and explicit unverified status.
- Targets, not guarantees: total idle used RAM below 1 GB, shell PSS below 200 MB, average idle desktop CPU below 1%; refine after C0. Report absolute and delta under matched conditions.
- Gate: targeted tests after each change, full suite after structural work; report exact test counts, logs, runtime limitations, failures, rollback and exact VM update instructions.

### C6 — Stable release
- Commit each coherent slice with scope, evidence and rollback; no unrelated feature additions. Verify fresh deployment, idempotence, normal CachyOS upgrade, Hyprland/Quickshell compatibility, reboot, login/logout/lock/suspend, recovery and selected apps.
- Preserve source attribution; inspect branch diff and confirm main remains unchanged. Only consider merging after Callum accepts VM and applicable hardware gates. No automatic merge or feature expansion.

## Checkpoint procedure

Before coding each slice, map the affected interfaces, service references, IPC, saved settings, package consumers and deployment sources; write/update targeted regression tests. After changes, run targeted and required structural suites, inspect dead references, and provide VM verification commands. Record actual results in progress rather than asserting untested runtime acceptance.

VM measurement commands (inside guest; use the same settings each run):

```sh
free -m
grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
ps -eo pid,ppid,comm,rss,args --sort=-rss | head -35
systemd-cgtop -b -n 1 --order=memory
systemctl --user list-units --type=service --state=running
# Substitute the measured process ID (include shell children when relevant):
sudo grep -E '^(Rss|Pss|Private_Dirty):' /proc/PROCESS_PID/smaps_rollup
```

Current evidence: prior source audit only (395 QML files, 63 QML service components, 31 Python backends, 106 official package entries and 14 AUR entries in upstream snapshot). No stripped version installed, no VM performance results, no source changes yet. Next implementation slice: C0 baseline when the VM is available; dependency trace and C1 preparation can proceed without running installers.
