# Desktop roadmap

The current target is the Arch KVM guest. Keep Mango, Quickshell, Foot and the C theme engine. The confirmed design requirements define scope. No new application, background service, key layout or hardware migration is assumed.

## Immediate release · v0.1 daily desktop

The release target is a bootable, reproducible Arch desktop with Mango, Quickshell, Foot, Hyprlock and the existing theme engine. Retain the current keyboard layout and bindings. The full [design specification](Desktop_Design_Requirements.md) remains the future backlog. The historical implementation waves below do not gate this release.

| Area | v0.1 expectation | Evidence and release gate |
|---|---|---|
| Session and recovery | Boot into a usable desktop or recover from a TTY. Foot, workspace controls and lock work independently of the shell. | Fresh stock Arch VM booted into Mango and opened Foot. Super+Shift+L locked and unlocked; unlock was slightly delayed. The rescue configuration started from the VM TTY. |
| Everyday workflow | Keyboard launcher, workspaces, terminal, application windows, sound, microphone, networking and file selection. | Existing features are in place. Verify physical keys, real applications, available Wi-Fi or Bluetooth, portal dialogs and required work or study workflows. |
| Footprint | Event-driven shell with lazy previews and no new background services. | Two fresh-login idle samples were unchanged: Mango RSS/PSS 160,952/104,400 kB; Quickshell RSS/PSS 412,000/344,569 kB. |
| Installation | Stock Arch packages, a fresh-account bootstrap and documented recovery. | Fresh Arch installation booted successfully. All 25 packages in the trial manifest were installed, and `./check.sh --all` passed. See [installation](INSTALL.md). |
| Physical hardware | RTX 4060 Ti with working DRM KMS, display modes, XWayland and a real game. | Requires an independent physical trial. Keep CachyOS and a tested external backup until the trial passes. |

Suspend, file-based automation, persistent history and retained visual editors are backlog features for v0.1. The approved scope exclusions in section 19 of the design requirements are removed, not backlog. If a specific deferred workflow turns out to be essential for daily use, add it to the release gate based on the trial.

Zed and Brave are now optional independent modules. The original clean-VM results below refer to the tested release revision; the current Linux manifest no longer requires Zed. Rerun the checks after updating the checkout. Compositor substitution and full cross-application theme adapters remain future work, not v0.1 release gates.

The later dark preference, default-app profile and static link deployment require a fresh VM regression run. Do not treat the earlier clean-install evidence as validation of these new changes.

Middle-click interception has been removed; Bluetooth and display tools are now declared. The optional Yazi palette adapter and updated manifest require new regression testing. Physical Bluetooth pairing, 180 Hz, gaming and comparable bare-metal idle measurements remain unverified.

Native display controls now replace Wdisplays in the manifest. Offline backend tests cover transaction and validation logic; live mode switching, rollback, multi-output layout and persistence need a new VM/physical trial. Do not remove the installed Wdisplays until the new page is verified.

### v0.1 VM checks

- The dependency list resolves against the local stock Arch `core` and `extra` sync metadata. The clean Arch trial booted to Mango, launched Foot, started the rescue configuration from a TTY, and passed lock/unlock; unlock was slightly delayed. All 25 packages in the trial manifest were installed. `./check.sh --all` passed, including rescue configuration validation without a generated theme, stock Foot config validation, disabled Mango watchers, recovery/restore coverage, theme isolation and the Quickshell suites (32 passed).
- Targeted deployment verified the workspace round trip, launcher, all three previews on demand, and the PulseAudio endpoint provided by PipeWire. The FileChooser portal exposed its interface. A private nested stock Mango trial failed to allocate DRM buffers in the VM.
- A 30-second ISS idle sample at 1280×800, with no clients and menus closed, recorded 0.258% busy system CPU across 16 vCPUs. Mango, Quickshell and both Mango readers accrued zero ticks. End PSS was 134.0 MiB for Mango, 682.7 MiB for Quickshell and 3.4 MiB for the two readers combined. The fresh-login samples were identical across two observations: Mango RSS/PSS 160,952/104,400 kB and Quickshell RSS/PSS 412,000/344,569 kB. The Quickshell process had undergone many reloads during the older sample; compare like-for-like cold and warm sessions before setting a memory target.

## Working-session baseline · 15 December 2026

A 30-second sample with F40, one 1280×800 output at scale 1, two clients on the active workspace and no menu open at either endpoint. The Quickshell process had already loaded several configuration revisions. This is a warm development session.

| Measurement | Result |
|---|---:|
| VM CPU busy across 16 vCPUs, excluding idle and I/O wait | 0.12% |
| VM memory used / available | 1,679 / 6,181 MiB |
| Swap used | 0 MiB |
| Quickshell proportional memory | 618.5 MiB |
| Mango proportional memory | 121.5 MiB |
| Two mmsg watchers combined | 3.4 MiB |
| VM process count including sampler | 295 |
| Root filesystem used | 5.9 GiB |

Repeat under the same conditions using /proc/stat and process CPU tick deltas, /proc/PID/smaps_rollup for PSS, free -m and df -h /. No CPU ticks accrued for Mango, Quickshell or either watcher during this sample. The virtual GPU exposed no busy or VRAM counters at the device path checked.

Compare a fresh login, repeated menu openings, theme changes and QML reloads separately before attributing memory growth to a specific feature. Measure time to the first usable frame for launcher and theme changes separately from IPC timing.

A follow-up sample showed 556 MiB of private dirty memory in Quickshell. This alone cannot establish a leak. Median read-only query time including process launch was 2.5 ms for `mmsg get all-tags` over 15 runs. Across 10 runs each, `quickshell ipc show` took 16.7 ms via /usr/bin, 16.9 ms via the local rebuild and 61.1 ms via the user compatibility wrapper. Mango's PATH selects /usr/bin for the existing shortcut commands. These numbers do not measure rendered response time.

## Consolidated audit · 15 December 2026

Second 30-second warm VM sample, Pantheon, 1280×800 at scale 1, tag 1 empty, wallpaper and panel only at both endpoints. Across 16 vCPUs, 50 of 48,007 ticks were busy by the earlier formula (0.104%, including six steal ticks). Mango, Quickshell and both mmsg processes each accrued zero ticks at 100 Hz. End PSS was 122.5, 678.6 and 3.5 MiB respectively, counting the watchers together. Quickshell had 614.5 MiB private dirty and gained 16 KiB PSS during the interval. Used/available RAM ended at 1,828/6,032 MiB, swap zero, 304 processes including sampler, root usage 5.9 GiB. No direct GPU busy or VRAM counters found. Wakeups and rendered timings remain open. Different theme and client counts prevent a regression or leak conclusion. Live process inspection confirmed all four processes outside the sandbox.

| Area | Evidence and remaining work |
|---|---|
| Packages and services | All 24 declared prerequisites satisfied. Inventories match 502 installed packages, 76 explicit native, one explicit foreign (tuios-bin), zero reported orphans. CachyOS repositories precede Arch. NetworkManager, SSH, firewall, SDDM, CUPS, audio and both portal backends running, Bluetooth inactive. No proven redundant service. Review printing need, portal registration and backend selection. Keep the Qt 6.12.1-compatible local Quickshell build while the package targets 6.12.0. |
| Reproduction | Chezmoi resolves to linux/chezmoi with clean status. Bootstrap covers a prepared account only. It lacks the VM marker here, misses qs and quickshell wrapper collisions and can block retries after interruption. Record repositories, login, service and hardware prerequisites. Review bluez-utils versus optional daemon, portals, base-devel and shell references to nano, fastfetch, duf and dust before changing dependencies. |
| Recovery | Separate Btrfs @, @home, @pkg, @log and FAT /boot. Root snapshots omit home and boot. No active snapshot timer found. Verify bootloader and kernel consistency, preserve user work and test an independent external restore before scheduled upgrades. |
| Core and interaction | Mango 0.19.15 and Quickshell 0.3.2 have tag and focus streams, workspace overview, Super releases and Alt+Space configured. Stream exits only warn. Global title cannot establish per-output fullscreen. Test multi-output click routing, Super chords and reconnect. Nine fixed buttons, persistent preview objects, synchronous app ranking, basic output/radio controls and 30 in-memory notifications cover part of §§2–6. Bound search work before adding files. Check installed tray, MPRIS, audio, networking, Bluetooth and power modules before adding helpers. |
| Appearance | Three fixed preview IDs, fallback colours and fixed geometry remain. C stages outputs but sequential renames can leave mixed files. Validate duplicate keys, shared-setting overrides, 64-entry capacity and format escaping. A temporary HOME alone cannot isolate live Foot or compositor effects. GTK, Qt app chrome, browser, editor and login coverage remain open. |
| Later scope | Grim, Slurp, wl-clipboard, cliphist, Foot and Yazi provide starting tools. Integrated capture, profiles, gaming, maintenance, advanced input and artwork workflows remain unverified or absent at this historical audit point. |

Lead ran ./check.sh successfully in its temporary home. Chezmoi verification, strict C compilation, QML and Zsh parsing, five templates across three palettes, JSON, Mango, Foot and invalid-input checks passed. This does not validate application, runtime QML behaviour, actual login or clean reconstruction.

## Approved architecture

The confirmed specification in Desktop_Design_Requirements.md governs scope. Section numbers below refer to it. Preserve current workflows until replacements pass their checks. Resolve trade-offs in order of reliability, performance, workflow, maintainability, consistency and completeness. Security and correctness always apply. Record unsupported capabilities and seek approval for scope changes.

- Keep MangoWC responsible for input, windows, layouts and outputs. Consume its actual IPC events once per session. Keep existing bindings, GB layout and nine reachable tags. Four permanent pills plus active or occupied extras can use those tags first. This does not prove dynamic workspace creation. Test compositor limits separately before choosing a fallback.
- Keep Quickshell and QML for presentation and shared session state. It already owns wallpaper, menus, desktop entries and notifications. A second shell would duplicate working interfaces. Reconsider only for a demonstrated capability gap or measured cost after profiling. Keep shell.qml for composition, screen selection, focus and IPC. Pass state to feature components and route actions back through named handlers. Load expensive views on demand. Stop unused subscriptions, timers and rendering. Fullscreen hides visuals while required privacy monitoring and recording controls remain available.
- Keep the single C17 theme.c, restricted TOML schema, CLI and original assets. Palettes own colours, style.toml owns common appearance, templates translate to native formats. Extend only for settings in use. No widget-specific palette copies. Permit explicit lock/login exceptions. Keep independent app repositories separate.
- Chezmoi deploys static config, templates and assets. Only the engine writes Mango theme.conf, Foot theme.ini, starship.toml, Hyprlock config, themes/active.json and themes/current. Preserve direct Mango reload, Quickshell watch, Foot live colours (new windows for geometry/fonts), next Starship prompt and next Hyprlock invocation. Recheck each path on integration.
- Editors preview and validate source changes, show a diff and reconcile explicitly with the checkout before targeted deployment. Keep machine overrides, builds, credentials, logs, history and caches outside portable config. Keep clipboard session-only and notification retention separate. No automatic pushes.
- Reuse PipeWire/WirePlumber, NetworkManager, BlueZ where available, existing portals and native package tools. Prefer events and shared queries. Poll only when needed at a rate suited to visibility. Keep core operation offline. Missing optional backends must leave unrelated features usable.
- Treat packages/desktop.txt as the current prerequisite list. Separate runtime, build/check and optional hardware roles before adding requirements. Inventory files are observations. For each dependency record the function, existing alternatives, install footprint, resident cost, permissions, maintenance and disable path. Require approval for additions, removals, new services or major substitutions. Avoid a second notification server, audio stack, launcher, indexer or per-feature daemon.

## Implementation sequence and ownership

Baseline 0583306 is the approved starting point for A–C. Use one isolated worktree per task, temporary homes and no live session IPC. Review diffs and integrate one at a time. Only the lead coordinates shared files, deployment, live tests and rollback. Further commits or pushes require permission.

Paths below are relative to linux/, with QML files under chezmoi/dot_config/quickshell/. New paths are proposals. Agree on test inputs and expected outputs first. Each owner supplies isolated tests in its own tests/<task>/ directory.

| Task | Exclusive ownership | Evidence required before integration |
|---|---|---|
| A · Rebuild and recovery (§12,15) | bootstrap.sh and tests/A/ | Preflight every managed destination including wrappers and symlinks. In disposable homes prove first run, rerun preserving selection, interrupted install recovery and refusal of conflicts without data loss. Demonstrate file, component and full restore with previews and uncommitted changes preserved. |
| B · Theme reliability (§7,14) | theme-engine/ and tests/B/ | Preserve CLI and five outputs plus selection. Test all palettes, invalid names, values, paths, missing assets, escaping, concurrent applies and forced late publication failure. Retain or restore prior outputs and report reload failures. Isolate terminal and IPC effects. |
| C · Shell measurements and compositor feasibility (§2–4,16) | tests/C/ only | Capture repeatable read-only metrics and sanitised event fixtures. Check output identity, tags, focused versus fullscreen state, both overviews, layout and restore interfaces, watcher loss and reconnect. Distinguish command replies from visible results. Flag unsupported operations. |
| Lead · integration | ROADMAP.md, README.md, check.sh, manifests, Chezmoi metadata, wrappers, rebuild script, Mango config, shell.qml, shared QML, style, palettes and templates | Review package roles, console access and rollback before live trials. Run isolated checks, inspect targeted diffs, verify complete reload and original behaviours. Restore affected targets on regression. |

After A–C, the lead publishes only the shared fields, actions and test fixtures needed by the next tasks. Assign one owner per listed component. Keep shared changes with the lead. Later waves depend on verified interfaces from preceding waves, with independent tasks within each wave.

### Initial implementation results

| Task | Verified from baseline 0583306 plus the integrated changes | Still open |
|---|---|---|
| A · Bootstrap and restore | Disposable-home first install, conflict refusal, retry after interruption, preserved selection on rerun, and previewed file, component and full static restore with private backups. Restore preserves checkout edits and generated theme files. | Clean Arch reconstruction, independent fallback session, TTY drill, Btrfs and external restore. |
| B · Theme reliability | All 15 renders matched the baseline byte for byte. Isolated tests covered malformed input, 30 competing applies, injected final publication failure with and without previous files, and simulated live-update failures. | Live Mango, Quickshell and Foot propagation. A process crash or power loss can interrupt publication. |
| C · Measurements and Mango | The read-only sampler passed its smoke test. Local help exposes tag, monitor, client and focus watch streams. Mango's parser accepted separate overview actions, layout selection and minimized-window restore. Synthetic fixtures exercise output identity, focus versus fullscreen and state replacement after stream loss. | Real client payloads, output routing, stream recovery and rendered behaviour. No documented dynamic tag creation or generic session restore was found for this version. |

`./check.sh --all` passed the integrated offline suites. A private Mango probe reported two output names and nine tags per output, but DRM buffer allocation failed, outputs were 0×0 and the test compositor crashed during dispatch probing. The sandboxed software-renderer retry failed because Mango still required a DRM device. This leaves multi-output behaviour, the scope of both overview actions and frame latency open. Use real event samples before defining the shell's client fields.

### Current VM validation · b299357

- Bootstrap from the committed source passed in a disposable home without Wayland, Mango IPC or a user bus. Selective restore previewed the edit, backed up the exact edited file and preserved generated theme state.
- In the running 1280×800 Mango session, launcher IPC opened a rendered menu with focused search and dismissed it. Mango tag dispatch switched from tag 1 to 2 and back. Physical key bindings and workspace clicks remain open.
- The rebuilt engine switched Pantheon to F40 and back, reporting one Foot terminal updated each time. Captures showed the panel and translucent Foot surface change while the same test window stayed open. All six generated files matched their original bytes after restoration. The installed engine executable was left in place.
- A real Mango client query confirmed `monitor`, `is_visible`, `is_focused` and `is_fullscreen` for the test window. A fullscreen Foot window visually covered the panel. Mango still reported the panel layer, so the test did not verify that the shell suspends panel rendering. The test window was closed and the session returned to Pantheon on tag 1.
- A 30-second warm sample immediately after the first validation run had one 1280×800 output at scale 1, no clients and no menu. Busy CPU was 0.233% across 16 vCPUs. Mango, Quickshell and both mmsg watchers accrued zero CPU ticks. Quickshell PSS fell from 635.6 to 587.6 MiB during the sample. End PSS for Mango and the combined watchers was 122.5 and 3.5 MiB. Swap use was zero and both endpoints had 304 processes. The changing Quickshell memory warrants separate cold-login and repeated-use tests.

### Core shell changes and graphical validation

The panel now shows four permanent workspace pills, with additional pills for active or occupied tags. It uses Mango's tag numbers and retains all nine existing shortcuts. The active pill uses the current theme accent. The shell checks visible fullscreen clients per output and unmaps that output's panel while preserving keyboard access to the launcher.

The two shared watchers read tag and client snapshots. A lost stream clears its own state and retries after 250 ms, backing off to 15 seconds during continued failures. A new valid snapshot replaces the previous state. With client data unavailable, the panel stays accessible.

Verified the live watch payload keys `all_tags` and `clients`. The full offline suite passed. A private Quickshell process exercised the QML against synthetic snapshots for two outputs, including watcher exits, reconnect, focus separate from fullscreen, and removal of stale tags.

Targeted Chezmoi deployment verified all four QML files. Automatic reload did not pass the readiness checks, so Quickshell was restarted while Mango kept running. On the single 1280×800 output, captures confirmed four idle pills, an elongated active workspace 5, an occupied workspace 5 visible from workspace 1, and its removal when emptied. A test Foot window proved panel unmapping and return. The launcher still opened through IPC during fullscreen. Both Mango readers launched new processes after being stopped individually. The temporary Foot window was closed and the session returned to workspace 1. Physical clicks, keyboard shortcuts, real multi-monitor behaviour and client-stream activity during window movement remain open.

A 30-second post-restart sample used Pantheon, the same output and an empty workspace with menus closed. System CPU busy was 0.292% across 16 vCPUs, with zero CPU ticks for Mango, Quickshell and both readers. Quickshell PSS fell from 378.7 to 318.2 MiB. End PSS was 122.5 MiB for Mango and 3.4 MiB for both readers combined. The earlier samples were from a long-running Quickshell process, so measuring resource impact requires comparing sessions of similar age and use.

### Launcher interaction

The launcher now loads on demand. It starts with focused search and supports `app:` and `action:` prefixes. Existing application results and ranked matching are preserved. The initial Tab reaches the shared power controls, and Shift+Tab from the first action returns to search. Logout, restart and shutdown require confirmation with Cancel focused. Outside click and Escape dismiss the palette. Sleep remains gated by VM recovery.

Offscreen Qt tests verified search, explicit activation, selection, Escape, Tab and Shift+Tab, and confirmation through captured signals. The initial live deployment was rolled back when IPC was briefly unavailable. The retry waited for readiness and loaded automatically in the existing Quickshell process. Captures confirmed the centred launcher, focused input, power controls and existing System Controls on the VM display. Live physical input, click-away across outputs and actual power actions remain untested. Additional providers, adaptive ranking and retention decisions remain in scope.

### Panel calendar

The clock and launcher action open a themed, Monday-first month view on the selected display. The popup is loaded only while open. Offscreen tests covered keyboard navigation, mouse date selection, leap day and returning to today. Automatic reload kept the existing Quickshell process. Live captures confirmed the compact popup beneath the clock and the launcher still rendered. Physical input and placement across multiple outputs remain open. Calendar accounts, events and external providers are outside this month-view feature.

### Panel system tray

Quickshell now hosts StatusNotifier items in the panel. An empty tray shows a Tray button that opens a status popup. Active icons replace the button, passive items stay hidden, and items that need attention use the theme accent. It forwards activation, secondary clicks and scroll input to the application and uses Quickshell's native menu support for menu requests. The implementation uses the existing session bus and Quickshell modules.

Offscreen tests covered button activation, menu-only items, keyboard menu access and horizontal and vertical scrolling. In the VM a temporary D-Bus item registered, rendered its icon, hid when passive, reappeared when active and disappeared when the fixture exited. The shell reloaded in the existing process. Real application menus, dense and narrow panel layouts, and multiple monitors remain open.

### Everyday panel and quick settings

Shared PipeWire, NetworkManager and BlueZ state feeds the panel and quick settings. The panel has an output meter with scroll to adjust, network and Bluetooth indicators, and an application icon. Quick settings holds Themes, Power and Notifications. On compact panels, the volume meter opens all settings. Tray overflow opens a scrollable tray view. Input/output selection, microphone mute, saved Wi-Fi selection and paired Bluetooth connections reuse the existing backends.

Offscreen tests covered focus, compact layout, scrolling and device actions with mocked backends, including confirmation before switching or disabling active Wi-Fi. Live checks matched the panel's 60% volume to PipeWire, confirmed Ethernet and absent radio adapters, and verified that fullscreen hid and restored the panel. The initial rollout rolled back after a reload error. Removing the inline button type and applying components before the shell let the same Quickshell process load the batch. Actual narrow and multiple outputs, radio devices and multi-device routing remain open.

On F40 at 1280×800 with workspace 1 empty and menus closed, 30-second system busy CPU was 0.198% before and 0.254% after. Quickshell and both Mango readers accrued zero CPU ticks in both samples. Quickshell PSS ended at 536.3 MiB before and 479.7 MiB after. These were short snapshots around a configuration reload and menu tests, so repeat measurements are needed to attribute the difference.

### Launcher search providers

The launcher includes workspace switching, shortcut lookup and basic arithmetic. Workspace results use Mango state for the current output. Shortcut search reads direct bindings from the main Mango configuration on demand and copies the chord on activation. Calculator input uses a bounded arithmetic parser. Results can be copied without involving a command interpreter.

Offscreen tests covered result ranking and filtering, workspace activation, shortcut selection, calculator errors and keyboard navigation. The new launcher rendered after live reload. Five warm VM runs from an empty 1280×800 workspace showed a median 143 ms from sending launcher IPC to the first detected change in the search area, with a maximum of 146 ms. This measure includes process launch and screenshot polling. First usable frame, live keyboard activation, shortcut include files, indexed providers and adaptive ranking remain open.

### Notification banners and Do Not Disturb

The existing notification server now supplies transient banners with no keyboard focus. The Notifications centre has a manual Do Not Disturb toggle. The latest eligible notification replaces the banner. Fullscreen, a shell menu and Do Not Disturb suppress previews without emptying history. The banner clears when closed or expired, and suppressed banners are not replayed.

Offscreen tests verified replacement, expiration and suppression. Live transient notifications appeared and expired while Foot retained focus. A quiet notification appeared in the centre without a banner, and fullscreen suppressed a banner without replay after exit. Quickshell reloaded in place. At this stage manual Do Not Disturb reset on reload. Persistent searchable history, retention and exclusions, scheduled or profile-controlled Do Not Disturb, and multi-monitor policy remain open.

### Dynamic Island · notification presentation

The first slice shares a theme-aware notification card between the centred banner and the notification centre. App actions are available while the sender's notification is live. Banners show up to two app actions and leave keyboard focus with the current app. The centre searches the existing 30 in-memory entries by app, title and body. Keyboard navigation covers the results and their actions. Manual Do Not Disturb now survives shell configuration reloads.

Offscreen tests passed for search, result and action navigation, dismissal, replacement and suppression. The private D-Bus burst test sent 40 notifications, verified the 30-entry cap and latest banner, and verified Do Not Disturb after an actual reload. In the VM a three-notification burst showed the last banner while Foot kept focus. The searchable centre showed a notification sent during Do Not Disturb, and fullscreen suppressed previews without replay. A timestamp-only change did not trigger a reload, so the first validation rolled back. The retry used a temporary comment, restored the exact source and confirmed that Do Not Disturb persisted through both reloads.

A 30-second F40 sample after deployment, with one 1280×800 output, no windows and no menu, measured 0.273% system busy CPU. Mango, Quickshell and both readers accrued zero CPU ticks. End Quickshell PSS was 510.2 MiB. The sample followed reloads and live tests. Repeat comparable sessions before attributing any resource change. Multi-activity pills, multiple monitors, scheduled Do Not Disturb and persistent history with retention and exclusions remain open.

| Earlier long-term waves and requirements | Parallel components and acceptance |
|---|---|
| 1 · Foundation (§1,12,15) | Close A–C findings. Prove offline TTY recovery and an independent fallback session, review Btrfs subvolumes and boot recovery, and test reconstruction in a separate approved VM. Verify session startup, portal registration and service prerequisites. Keep risky live operations blocked until recovery is proven. |
| 2 · Core (§2,3,7,13,14) | Panel.qml owns configurable pills, tray, calendar, status and fullscreen behaviour. Workspaces.qml owns output-aware selection, moves, layouts and distinct overviews. Lead integrates central theme fields, app adapters and shortcut definitions. Check reachable tags, focus, HJKL proposal, conflicts, existing chords, terminal artwork and visible changes across palettes. |
| 3 · Interaction (§2,4,5) | Launcher.qml owns focused search, first Tab to power, prefixes, local resettable ranking and all §4 providers as available. NotificationHistory.qml and island components share one server, searchable retained history, exclusions and DND. SystemControls.qml owns consolidated power, network, display and audio. Clipboard owner proves session expiry, exclusions, pin and clear for images/text. No command execution on typing. Verify simultaneous activities, dismissal and safe power handling. |
| 4 · Customisation (§3,7,13,15) | Theme editor, shortcut editor and workspace preset owners work separately. Verify picker, extraction modes, contrast warnings, preview/revert, static wallpapers, raw edits, import/export, generated reference, contextual chords, remap recovery and supported session restore without losing work. |
| 5 · Utilities (§6,8) | Verify player switching, routing, capture/copy/save, basic annotation, local OCR, basic colour sampling, manual recording and privacy attribution. Prove portal and encoder support. |
| 6 · Profiles (§9) | Test General as sole initial base, reversible stacked modifiers, manual precedence, file-based rules, cooldowns and history. Expiry must preserve unrelated edits. |
| 7 · Integrations (§10–12) | Verify provider delegation, global gaming modifier cleanup, performance overlay and controller status. Verify diagnostics, native package/update workflows, snapshots and external restore without silent reboot. |
| 8 · Validation (§15–18) | Lead records evidence against each requirement, documents settings, dependency rationale, troubleshooting and edit/apply/commit/push/pull procedure. Repeat clean install, restart and approved recovery drills. Physical RTX 4060 Ti and 180 Hz testing requires separate approval before deployment. |

## Continuous acceptance and decisions

For each task record revision, environment, test, result, resource delta and remaining limitations here. Run ./check.sh plus targeted failure and integration tests. Check offline start, missing devices, module disablement, permissions, secrets and rollback. For UI changes verify keyboard and mouse, visible focus, Escape, outside click, focus return, all palettes, normal and narrow outputs and multiple monitors when available. Repeat interactions and inspect logs. Leave untested items open.

Use the baseline method above with the same output, clients, theme and session age. Separate cold login, steady idle, repeated open/close, theme cycles and QML reloads. Track PSS, private memory, CPU deltas, wakeups where measurable, processes, storage, startup and first usable frames for launcher, settings and coordinated theme changes. Report sample counts, median and tail latency. Compare compositor effects, overlay and manual recording independently. Measure GPU, VRAM, FPS, frame pacing and input responsiveness on supported hardware. Investigate regressions before setting budgets.

- **Approved** architecture, initial Git baseline and isolated implementation of A–C. Live deployment remains separate.
- **Before UI changes** approve final panel geometry, keymap and modifier. Preserve current shortcuts meanwhile. Confirm search roots, history exclusions and retention before collecting personal data.
- **Before backend changes** review capability evidence and costs for remapping, manual recording, snapshots, backups and updates. Decide destinations, schedules, retention, software and service changes explicitly.
- **Separate safety gates** require permission for privileged changes, host access, session restart, lock, suspend, reboot, shutdown or hardware migration. Keep suspend absent until VM console recovery and SSH persistence are verified and testing is explicitly approved. Never automate lock or suspend tests.

## Scope revision — 16 December 2026

The user approved 15 feature exclusions, listed in section 19 of Desktop_Design_Requirements.md. Prioritise removal of their code paths, UI routes, direct shortcuts, background processes, tests and exclusive dependencies. Preserve basic capture, colour sampling, audio mixing, static theming, file-based profiles/automation, global gaming settings, controller status, native package workflows and basic diagnostics. No final keymap has been approved. Historical test results above are retained as evidence, not as commitments to removed functionality.

## Approved keymap

Use KEYMAP.md for the confirmed Super/Alt split and numbered layout selector. Earlier provisional shortcuts are historical. Do not add global bindings for every utility; validate the new bindings on the VM. Removed-feature implementation cleanup remains separate. Ignore performance-overlay work in this batch.
