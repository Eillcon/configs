# Desktop roadmap

The current target is the Arch KVM guest. Keep Mango, Quickshell, Foot and the C theme engine. The confirmed design requirements define scope. No new application, background service, key layout or hardware migration is assumed.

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
| Later scope | Grim, Slurp, wl-clipboard, cliphist, Foot and Yazi provide starting tools. Integrated capture, profiles, gaming, phone, maintenance, advanced input and artwork workflows remain unverified or absent. No tracked controller visualiser found. Check for external assets before implementation. |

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

| Wave and requirements | Parallel components and acceptance |
|---|---|
| 1 · Foundation (§1,12,15) | Close A–C findings. Prove offline TTY recovery and an independent fallback session, review Btrfs subvolumes and boot recovery, and test reconstruction in a separate approved VM. Verify session startup, portal registration and service prerequisites. Keep risky live operations blocked until recovery is proven. |
| 2 · Core (§2,3,7,13,14) | Panel.qml owns configurable pills, tray, calendar, status and fullscreen behaviour. Workspaces.qml owns output-aware selection, moves, layouts and distinct overviews. Lead integrates central theme fields, app adapters and shortcut definitions. Check reachable tags, focus, HJKL proposal, conflicts, existing chords, terminal artwork and visible changes across palettes. |
| 3 · Interaction (§2,4,5) | Launcher.qml owns focused search, first Tab to power, prefixes, local resettable ranking and all §4 providers as available. NotificationHistory.qml and island components share one server, searchable retained history, exclusions and DND. SystemControls.qml owns consolidated power, network, display and audio. Clipboard owner proves session expiry, exclusions, pin and clear for images/text. No command execution on typing. Verify simultaneous activities, dismissal and safe power handling. |
| 4 · Customisation (§3,7,13,15) | Theme editor, shortcut editor and workspace preset owners work separately. Verify picker, extraction modes, contrast warnings, preview/revert, wallpaper scheduling, raw edits, import/export, generated reference, contextual chords, remap recovery and supported session restore without losing work. |
| 5 · Utilities (§6,8) | Media/mixer, capture/annotation and privacy owners verify player switching, lyrics fallback, routing, DSP bypass, capture/copy/save, irreversible exported redaction, local OCR, picker, recording and privacy attribution. Prove portal and encoder support before selecting a shared recorder. |
| 6 · Profiles (§9) | Profile resolver, automation editor and Pomodoro owners test General as sole initial base, reversible stacked modifiers, manual precedence, scoped commands, rule previews, cooldowns and history. Expiry must preserve unrelated edits. |
| 7 · Integrations (§10–12) | Gaming owner verifies provider delegation, per-game settings, modifier cleanup, optional overlay and explicitly enabled gameplay replay. Controller owner verifies tests separately from a noninteractive background DualSense display. Phone owner tests paired local transfers and permissions on iOS first, Android second. Maintenance owner tests diagnostics, package review, previewed cleanup, snapshots, external restore and guarded full updates without silent reboot. |
| 8 · Validation (§15–18) | Lead records evidence against each requirement, documents settings, dependency rationale, troubleshooting and edit/apply/commit/push/pull procedure. Repeat clean install, restart and approved recovery drills. Physical RTX 4060 Ti and 180 Hz testing requires separate approval before deployment. |

## Continuous acceptance and decisions

For each task record revision, environment, test, result, resource delta and remaining limitations here. Run ./check.sh plus targeted failure and integration tests. Check offline start, missing devices, module disablement, permissions, secrets and rollback. For UI changes verify keyboard and mouse, visible focus, Escape, outside click, focus return, all palettes, normal and narrow outputs and multiple monitors when available. Repeat interactions and inspect logs. Leave untested items open.

Use the baseline method above with the same output, clients, theme and session age. Separate cold login, steady idle, repeated open/close, theme cycles and QML reloads. Track PSS, private memory, CPU deltas, wakeups where measurable, processes, storage, startup and first usable frames for launcher, settings and coordinated theme changes. Report sample counts, median and tail latency. Compare effects, animated wallpaper, DSP, overlay and replay independently. Measure GPU, VRAM, FPS, frame pacing and input responsiveness on supported hardware. Investigate regressions before setting budgets.

- **Approved** architecture, initial Git baseline and isolated implementation of A–C. Live deployment remains separate.
- **Before UI changes** approve final panel geometry, keymap and modifier. Preserve current shortcuts meanwhile. Confirm search roots, history exclusions and retention before collecting personal data.
- **Before backend changes** review capability evidence and costs for remapping, DSP, lyrics, recording/replay, phone, snapshots, backups and updates. Decide destinations, schedules, retention, software and service changes explicitly.
- **Separate safety gates** require permission for privileged changes, host access, session restart, lock, suspend, reboot, shutdown or hardware migration. Keep suspend absent until VM console recovery and SSH persistence are verified and testing is explicitly approved. Never automate lock or suspend tests.
