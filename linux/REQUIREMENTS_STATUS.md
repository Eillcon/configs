# Requirements coverage — experimental/full-desktop

Against Desktop_Design_Requirements.md. Candidate code exists, not proof of acceptance. Earlier regression success at 0faacbf does not validate the later commits.

| Section | Implemented or partially implemented | Outstanding |
|---|---|---|
| Foundation, architecture | Arch/Mango/Quickshell/Foot/chezmoi, existing C theme engine, modular pages and scripts | Reproducibility on fresh physical install |
| Panel and desktop | Workspace pills, tray, controls, calendar, central activity pills, configurable panel padding/spacing | Full panel layout, every configurable widget and activity |
| Windows and workspaces | Layouts, overview, explicit launch presets, save/inspect assignments | Accurate restoration and automatic session restore |
| Launcher | Apps, actions, bounded file/project search, calculator, units, symbols, game search, persistent rank | Full end-to-end keyboard/accessibility and provider coverage |
| Notifications and island | Notification history, DND and profile rules, central clock/media/Pomodoro/gaming/volume/mic/notification activity pills | Remaining event providers (capture, transfers, recording, battery, brightness, USB, updates, privacy), hover expansion and visual acceptance |
| Audio and media | MPRIS, stream mixer, optional local lyrics | Per-app routing, DSP, EQ and full controls |
| Theme | Central engine, dynamic picker, create/import/export/archive, palette editing/extraction and style | All app adapters, animated/per-output wallpapers and schedules |
| Capture and privacy | Screenshots, gallery, optional annotation/OCR/color picker, recording controls | Isolated-window capture, advanced annotation/redaction, privacy attribution, replay validation |
| Profiles and automation | Base/modifier state, DND rules, gaming detection | General action engine, delays, reversible rules and schedules |
| Gaming | Steam/manual/exported shortcuts, optional launch flags, controller UI | Complete provider discovery, automatic replay/overlay lifecycle, per-game compatibility |
| Phone | Paired-device list, explicit file/text share | Remote controls, transfer history, platform capability tests |
| Maintenance | Queries, confirmed native package operations, pre-upgrade snapshot gate, storage estimates, diagnostics, Git patches | Scheduled updates, retention, cleanup, safe restore/backup |
| Input | Shortcut editor, provisional direct test shortcuts, configurable modifier groups and conflict checks | Physical remap, contextual keys, final modifier decision |
| Terminal and apps | Existing terminal appearance and core theme adapters | Remaining application adapters, art customization |
| Acceptance | Existing offline suites and added unit cases | Rerun on latest revision, live validation and physical benchmarking |

## Consolidated acceptance

1. Snapshot VM if available. Log out of Mango before updating the linked checkout. Do not update the physical host.
2. In the VM SSH session, inspect git status, then run `git pull --ff-only`, `./check.sh --all`, and only if successful `./bootstrap.sh` from linux/.
3. Log in to Mango and run `quickshell log --tail 100 --no-color` from Foot (not an SSH shell without Wayland environment). Run the existing performance sampler `./tests/C/sample.sh 30` from linux/.
4. In one live pass: keyboard-only launcher/shortcuts; workspace overview and layouts; panel/tray/calendar; display rollback/confirm; theme switch/editor; notification/DND/timer; media/audio; clipboard opt-in and clearing; capture/gallery/OCR; game list/controller; phone; diagnostics/package queries/recovery read-only. Check logs after the pass. Optional packages and hardware absence are recorded as blocked, not passed. Do not perform a package upgrade, rollback or deletion merely to test UI.
5. Physical-only checks include NVIDIA/VRR, real monitor layouts, Bluetooth/Wi-Fi, controller, actual games, encoder and iPhone compatibility. Compare idle CPU/RAM and gaming performance with a controlled baseline before migration.

No fixed performance result or complete acceptance is asserted.
