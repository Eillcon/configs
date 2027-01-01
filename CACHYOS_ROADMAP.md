# CachyOS desktop — final implementation plan

Branch: `cachyos`. Scope agreed 2027-01-01. This supersedes the earlier migration roadmap and conflicting historical instructions. Do not redesign the desktop or reopen approved feature decisions.

## Objective

Take the existing stripped Impasto code in `linux/impasto/`, modify it to look like Callum's original desktop, remove unwanted installer applications and repository bloat, then reduce measured resource usage. CachyOS owns the OS. Impasto is the code foundation, not a separate product to integrate or run alongside another shell. Import useful existing personal code into that foundation, not the reverse. Reuse working implementations rather than rebuilding them. Keep main untouched.

## Current checkpoint

The integrated source now includes the personal profile inheritance and editor, original wallpapers, Foot/Starship palettes, application-role generation, Chezmoi deployment and all fifteen approved removals. The canonical installer leaves CachyOS OS provisioning alone. See the latest CACHYOS_PROGRESS.md checkpoint for implementation specifics. Runtime acceptance on CachyOS, existing terminal recolouring in a live session, real Chezmoi deployment and matched performance measurements remain outstanding; static checks do not establish visual parity or speed improvements.

## Approved feature scope (approved)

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

Removing means remove the feature's routes, controls, shortcuts, settings, IPC commands, dedicated components, services, backend scripts and exclusive dependencies where proven unused, not just hide its button. Preserve user data and unrelated installed applications. Do not remove shared functionality or packages required by any retained feature, CachyOS, or independent app configurations. Remove widget-only presentations of retained features, not their services or remaining island/panel controls. Retain applicable licence notices; upstream branding is not a design requirement.



## 1. Apply personal appearance

- Use the existing Impasto shell, settings, interaction model and retained services. Modify its styling directly; do not migrate the whole shell into the former personal-shell architecture.
- Inspect the original main branch appearance engine, themes F40/ISS/Pantheon, presets, wallpapers, panel geometry, typography, colours, spacing, radius, blur, transparency and animation settings. Reuse original working code and assets where applicable.
- Match the original visual design across panel, island, launcher, dock, settings, notifications, lock and popups. Preserve retained functionality and keyboard/mouse operation.
- Integrate original theme/preset inheritance, individual and global reset, live preview, Apply/Clear and committed-versus-preview semantics into the existing settings UI. Use one authoritative appearance state; no duplicate palette engines.
- Restore original Foot and Starship configurations, gradient modes and indexed ANSI live palette updates for existing Foot windows. Preserve original app adapters and personal keybinds.
- Acceptance: theme switching, preview/discard/apply/reset, existing and new terminal windows, retained settings and shortcuts work. Report any unsupported live properties.

## 2. Clean repository, packages and deployment

- Remove Spotify from default installer selections and audit other bundled apps against approved roles and retained feature dependencies. Remove unused assets, scripts, dependencies, services, obsolete routes and duplicate implementations only after tracing consumers.
- Preserve personal defaults: Brave, Zed, Foot, Yazi, Zsh, Starship, Mise, btop and existing useful shell utilities. Gaming (Steam, Lutris, GameMode) remains optional. Do not uninstall existing user applications or erase user data.
- Keep the stripped Impasto directory as the implementation foundation. Bring useful original configuration and deployment code into it as needed. No wholesale relocation or second shell.
- Restore Chezmoi as the sole managed-file deployment engine, reusing existing deployment code. Consolidate package selections and optional stacks; eliminate competing file-copy deployment and obsolete provisioning paths after verification.
- Preserve install.sh, cpull, csync, cdiff, cpush and cl workflows. Support dry-run, safe repeat installs, local change protection and rollback. CachyOS owns kernel, bootloader, drivers, repositories and OS tuning; do not rewrite them.
- Acceptance: clean CachyOS VM install and repeat sync succeed; no duplicate managed files or default unwanted apps; retained features have required dependencies; existing user data preserved.

## 3. Reduce resource usage

- Record baseline on the current stripped desktop before performance changes, using identical VM resources, display mode, wallpaper and idle conditions. If unavailable, explicitly record why.
- Profile startup, shell/child PSS, system memory (MemAvailable), idle CPU, process and service inventory. Repeat idle measurements three times after two minutes of settling.
- Lazy-load settings and rarely used panels where beneficial. Gate optional polling, spectrum, lyrics and other sampling on actual demand. Remove duplicate processes, unnecessary timers, watchers and startup work. Preserve notification delivery, clipboard, media, timer accuracy, authentication and intended visual effects.
- Measure before/after under matched conditions. Do not claim savings without evidence or trade away retained functionality. Hardware-dependent features require physical verification or explicit unverified status.

## 4. Final acceptance and delivery

- Run targeted tests during implementation and full regression tests after structural changes. Audit all 15 removals and retained features, package consumers, deployment conflicts and stale references.
- Verify fresh installation, repeat installation, update/sync, reboot, login/logout/lock, appearance editing, live terminal updates, shortcuts and selected applications. Preserve password/TTY recovery.
- Commit and push coherent changes to cachyos. Provide one consolidated VM verification sequence, actual test results, measured performance deltas, blockers and rollback instructions. Do not merge main automatically.
- Stop only for a genuine blocker, destructive change or required missing information. No additional feature proposals, approval rounds, architecture redesigns or incremental cosmetic detours. Completion means a usable, personalised, lightweight desktop, not another planning cycle.

## Measurement commands

```sh
free -m
grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
ps -eo pid,ppid,comm,rss,args --sort=-rss | head -35
systemd-cgtop -b -n 1 --order=memory
systemctl --user list-units --type=service --state=running
# Substitute actual shell/child PID:
grep -E '^(Rss|Pss|Private_Dirty):' /proc/PROCESS_PID/smaps_rollup
```
