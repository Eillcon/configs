# Full desktop experiment

This branch is an implementation candidate against Desktop_Design_Requirements.md, not a release. Main is unchanged. Start in the VM and do not migrate hardware until validated.

## Deploy

Use a separate test checkout or snapshot of the VM. From the existing configs checkout, switch to experimental/full-desktop, run `./linux/check.sh --all`, then `./linux/bootstrap.sh`. Existing static links point to the checkout, so switching branches in a running desktop may trigger QML reload; switch from a TTY or an SSH session after logging out of Mango. Do not switch the live CachyOS host. The branch uses the existing Python dependency, Qt and Quickshell. Optional integrations are not installed automatically; see packages/optional-desktop.txt and review package names and costs first.

## New entry points

Search the launcher for Workspace layouts, Media player, Application audio mixer, Clipboard history, Screenshot capture, Pomodoro timer, Functional profiles, Game library, Controller testing, Phone integration, System diagnostics, Package management, Theme sources. System controls also links to Desktop tools. Configure portable settings in `chezmoi/dot_config/quickshell/desktop.json`. Static JSON is linked just like QML. Search prefixes: file:, project:, game:, symbol:, unit:, web:, command:, preset:, clipboard:. File/project searches are bounded, on demand and disabled until roots are explicitly listed. No indexing daemon. Only explicitly configured argv commands run and only on activation.

Examples to add to desktop.json (not automatically enabled):
- search.roots: ["~/Projects"]
- presets: [{"name":"Engineering","workspace":2,"apps":[["zed"],["foot"]]}]
- commands: [{"name":"Open project","argv":["zed","/absolute/project/path"]}]
- games: [{"id":"local:example","name":"Example","argv":["/absolute/path/to/launcher"],"extraArgs":[],"environment":{},"gamemode":false,"mangohud":false}]
- profiles: [{"name":"General","dnd":false},{"name":"Focus","dnd":true}]

The clipboard is opt-in, explicitly captured while the widget is open, text-only and held in shell memory. Nothing is written to disk. Never capture passwords. Theme source opening edits the repo; apply theme source changes with targeted Chezmoi deployment and theme reload. The GUI does not yet perform theme edits or palette extraction. The gaming modifier is manual and affects DND only. Steam discovery reads installed manifests; launch delegates to Steam. Per-game env/argv are applied to the provider process, not necessarily the actual Steam game. Use Steam launch options when necessary. Capture requires working Wayland protocols; region selection cancellation is safe. OCR is local, output copyable; annotation and colour picker delegate to optional tools. No recording or replay process is started. KDE Connect sends a specifically chosen file to a reachable paired device only. No pairing or permission changes are automated.

## Coverage against specification

| Section | Candidate implementation | Remaining / validation |
|---|---|---|
| 1,15 | Retain architecture, modular lazy tools, config JSON, optional dependency list | Clean installation and runtime validation |
| 2 | Existing panel, quick controls, display; visibility/height/workspace count preferences; contextual timer/gaming pills | Arbitrary widget order/position, keyboard layout indicator, narrow/multi-monitor test |
| 3 | Layout and overview actions, configured workspace launch presets | Real Mango command support, per-workspace restoration, automatic session save |
| 4 | Prefix search, bounded file/project search, symbols/unit conversion/web/configured commands/presets/Steam, session text clipboard | Adaptive ranking, image/automatic clipboard history, indexing |
| 5 | Existing notification island, timer and gaming pills, manual/profile DND | Persistent notifications, schedule, full activity orchestration |
| 6 | Native MPRIS view and per-stream PipeWire mixer | Lyrics, audio routing memory, DSP, artwork URLs beyond local files |
| 7 | Existing central engine, theme source selection/edit delegation | Visual editor, extraction, animated/per-monitor wallpaper, GTK/Qt/browser/login integration |
| 8 | Screenshot screen/region, copy/save, gallery, annotation delegation, OCR, picker | Window capture, irreversible redaction verification, recording/replay and privacy attribution |
| 9 | Pomodoro, configurable base DND, manual temporary gaming modifier | Persistent base, general rule engine/editor, precedence beyond DND |
| 10 | Steam manifest discovery, manual providers, per-game argv/env, optional GameMode/MangoHud, joystick test/battery | Automatic game lifecycle detection, full provider discovery, overlay/replay controls, DualSense visualisation |
| 11 | Paired device listing and explicit file sharing via KDE Connect | iOS/Android tests, clipboard transfer/remote control/history/filtering |
| 12 | Existing recovery and audit; on-demand diagnostics/logs/package search/orphans/update query | Guarded update execution, snapshot/cleanup UI, external backup workflow |
| 13 | Existing searchable bindings and shortcuts | Central generation/editor, key recording, contextual binds/remapping (modifier unapproved) |
| 14 | Existing Foot and Yazi integration | Fastfetch art and remaining application adapters |
| 16–18 | New offline fixtures and this evidence ledger | QML runtime, real device tests, resource/latency benchmarks, physical validation |

No privileged change, new input remapper, recording service, automatic updates, sleep action, destructive cleanup, new compositor, or hardware migration was enabled. These require real backend capability evidence and/or separate approval under the specification. Do not treat the remaining column as implemented. This is a broad first candidate, not full compliance.

## References

Quickshell 0.3.2 MPRIS and PipeWire module documentation; ArchWiki Screen capture; KDE Connect CLI upstream source. Check installed commands and compositor protocols before relying on optional functions.

## Second implementation slice

- Theme editor previews nine colors over the wallpaper, locks colors, warns about contrast, optionally extracts accent/full candidates from a small ImageMagick sample, and saves only after C template validation in an isolated directory. Save updates the existing repository palette and deployed copy; failures restore the original contents. Existing themes only: import/create/remove and full typography/effects editing remain manual.
- Automation/preferences page adds a visual draft rule builder and editable JSON. Rules cover time ranges (including midnight), exact app ID, gaming, fullscreen and workspace conditions where reported. DND priorities and manual override are explicit. Automatic gaming DND matches configured application IDs from existing Mango client events, no extra polling. No automatic custom command execution. Launcher ranking is session/reload-local, resettable.
- Recording and replay use one explicitly started GPU Screen Recorder transient user service with portal selection, bounded FPS and duration, opt-in audio and scoped stop/save operations. No auto-start on game launch. The UI reports requests, not proof of capture; check Status and the actual recorder output. No capture privileges, backend packages or portal changes are applied automatically.
- Additional tests cover rule precedence and overnight schedules. Full suites have not been run in the VM.

The coverage table above describes the first slice; the second slice supersedes its entries for palette editing/extraction, DND rules and rule editor, gaming DND detection, recording/replay controls, and session-local launcher ranking. Other gaps remain open. In particular: persistent notification data, image clipboard, DSP, robust per-device audio routing, DualSense background rendering, full session restore, full app theming, phone advanced features, privacy attribution, safe automatic upgrades and snapshots, and remapping still require implementation or validation. This branch is not a production-ready one-shot completion.

## Third implementation slice

- Opt-in persistent notification history now uses a private per-user file, age/count retention, application and text exclusions, transient-notification exclusion, debounced writes via stdin and reload of archived records without live action handles. Default remains off; configure explicit retention/exclusions before enabling. This is not a credential detector. Clear history explicitly to remove old persisted content when disabled.
- Controller page reads Linux joystick events without grabs or privilege changes. It includes live axes/buttons and a configurable outline; the optional desktop background DualSense overlay reuses the same event stream, starts only if enabled or the testing page is open, and is hidden on fullscreen. Device-specific button/axis mapping and access, connection/disconnection, vibration and rendering need real controller testing. No remapping.
- Shortcut editor operates on the existing authoritative Mango source, rejects new duplicate chords, validates with the compositor parser and rolls back the source on reported reload failure. Raw edits and direct binding insertion are supported; key recording and physical remapping remain open.
- Phone text sharing is explicit, using a selected reachable paired device. No background clipboard transfer or unrestricted remote control.

These supersede earlier gap descriptions for persistent notifications, controller visualisation and basic shortcut editing. Retention, joystick events and QML behaviour have not been validated on the target VM. Optional packages remain opt-in.

## Launcher test compatibility fix

The VM's first full regression run passed bootstrap, theme isolation, display and desktop Python tests, profile QML tests and the real Quickshell core test. The standalone Qt launcher test could not import Quickshell's embedded plugin. The launcher is now Qt-only again, with a debounced request signal and result acceptance guard; shell.qml owns the Quickshell process adapter. A new Qt test exercises asynchronous requests and stale-result rejection. Rerun the full suite before deployment.

## System controls test compatibility fix

The next VM run passed the launcher (including external search), calendar and tray tests. Standalone Qt could not load DisplaySettings through SystemControls. The display page is now injected lazily by shell.qml; the Qt test uses a mock component and checks loading, focus and unloading. The real display backend remains unchanged. Full regression and live shell validation remain required.

## Fourth implementation slice — maintenance and local integrations

- On-demand bounded storage scan, same-filesystem and no symlinks/hardlink double counts; shared extents and permission omissions prevent a reliable recoverable-space estimate. Nothing deleted.
- Package repository and installed info, explicit list, dependencies, history; explicit install/remove in Foot with native sudo and pacman confirmation. Full upgrade requires installed Snapper and successful root pre-snapshot; user must review notices and avoid critical work. No automatic upgrades or AUR builds. checkupdates errors distinguished from no updates.
- Read-only diagnostics, tracked Linux Git diff, private tracked-patch checkpoint, snapshot listing. Untracked files excluded from checkpoints; no automatic restore or snapshot rollback. Verify boot layout before system rollback.
- Provider-generated desktop shortcuts recognized for Lutris/Heroic and matching Faugus entries; no provider database scraping or execution on discovery. Gio delegates launch. Provider coverage is not guaranteed without exported shortcuts.
- Optional local .lrc/.txt lyrics in media.lyricsDirectory (Artist - Title filenames); no network metadata disclosure. Synchronized line display while media page open. Explicit sleep with confirmation.
- Offline unit cases added for package validation, storage, lyrics and provider shortcuts. Tests and runtime must still be run in VM. No new required packages installed; optional pactree/checkupdates, Snapper and Gio checked on invocation.

Still open: workspace/session restore, automatic image clipboard, persistent ranking/base profile, full panel/island settings and activities, DSP/routing, theme adapters/animated wallpaper, privacy attribution/advanced capture, rule actions, automatic game capture/full providers/per-game support, phone remote/history, scheduled updates/cleanup/rollback/backup, key recording/context/remapping, performance and physical acceptance. Do not mark these complete.

## Fifth implementation slice — local state and clipboard

- Launcher ranking and selected base profile are now stored in private local JSON with validated/bounded data and debounced writes. Ranking reset clears saved data; no query text is recorded. No automatic Git commits or push. A profile deleted from preferences falls back on load.
- Clipboard supports opt-in Wayland data-control watchers and session-only text/PNG history, search/pin/delete/clear/copy, up to four bounded PNG images. Both automatic capture and images default off. Set clipboard.images in preferences before enabling automatic capture. Runtime watchers stop when disabled; no content written to disk. Sensitive MIME hints and configured text exclusion patterns are used but cannot identify all passwords; do not enable around sensitive work. Images are searchable by dimensions, not OCR. Requires wl-paste watch protocol support and target validation; clipboard and image copies may not work without it.
- Added state validation and PNG limit tests. These features have not been executed on the VM.

## Sixth implementation slice — theme management

- Centre-positioned scrollable theme picker reads actual deployed palettes instead of three hardcoded IDs. New themes appear when reopened. Wallpaper and accent previews, keyboard navigation, and editor entry point.
- Create from a selected palette and an explicit static wallpaper, import a two-file theme bundle, export, and explicitly archive an inactive theme (both directories preserved; same-filesystem rename required). Shared style TOML editor validates using the native engine and updates both source/deployed copies; raw file editing, not full visual controls for every property. Unsupported wallpaper formats and duplicate IDs are rejected. No remote theme downloads. Login/browser/Qt propagation and animated/multi-monitor wallpapers remain open.
- Updated existing launcher power navigation fixture to include Sleep. All new code still requires VM regression and live UI tests.

## Seventh implementation slice — capture and workspace snapshots

- Capture all outputs, interactive region, focused output and focused window rectangle using existing grim/slurp backends. Window rectangle captures visible screen pixels (including overlaps), not isolated offscreen content. Region cancellation returns without writing an image. Focused-client geometry and output IDs require live Mango validation.
- Save and inspect a private workspace assignment snapshot using Mango all-clients, without window titles or executable command lines. Existing explicit application presets remain the launch mechanism; restoring saved assignments automatically is not implemented. No programs are launched from a captured snapshot.
- See REQUIREMENTS_STATUS.md for current coverage and the consolidated acceptance procedure. This is not a complete release.

## Provisional test shortcuts

All existing bindings are preserved. The following direct navigation keys use the existing Super+Ctrl menu convention; the final keymap is not decided. Press the same shortcut again to close its popup, or Escape to dismiss. Switching to a different page of the same popup keeps it open. The launcher shortcut reference also shows these actions.

| Shortcut | Action |
|---|---|
| Super+Ctrl+Space | Desktop tools / diagnostics |
| Super+Ctrl+A | Application audio mixer |
| Super+Ctrl+B | Bluetooth |
| Super+Ctrl+C | Clipboard history |
| Super+Ctrl+D | Display settings |
| Super+Ctrl+E | Visual theme editor |
| Super+Ctrl+F | Functional profiles |
| Super+Ctrl+G | Game library |
| Super+Ctrl+I | Controller testing |
| Super+Ctrl+K | Shortcut editor |
| Super+Ctrl+L | Package management |
| Super+Ctrl+M | Media player |
| Super+Ctrl+O | Phone integration |
| Super+Ctrl+P | Pomodoro timer |
| Super+Ctrl+R | Recording and replay |
| Super+Ctrl+U | Automation and preferences |
| Super+Ctrl+V | Capture, OCR and colour picker |
| Super+Ctrl+W | Workspace layouts and presets |
| Super+Ctrl+X | Storage analysis |
| Super+Ctrl+Y | Configuration recovery |
| Super+Ctrl+J | Calendar |
| Super+Ctrl+Shift+N | Network |
| Super+Shift+Tab | Current-window overview |
| Super+Tab | Workspace overview (existing) |
| Super+Ctrl+S | Quick settings (existing) |
| Super+Ctrl+N | Notifications (existing) |
| Super+Ctrl+T | Theme picker (existing) |

Source chords checked for conflicts; live IPC and VM regression still required. No new dependencies or privileged actions.

## Configurable modifier groups

The native Mango `var=` declarations near Key Bindings in `config.conf` control the shortcut groups. The Shortcut editor exposes these definitions as editable drafts and checks conflicts after variable expansion. Existing default chords are unchanged, including tap Super. Set a group to a different modifier or combination, then validate/save; overlapping groups may need individual binding changes before saving. `system_leader` controls the entire former Super+Ctrl desktop menu group. `window_leader` and `window_extra_leader` preserve the existing Alt and Super window commands; `navigation_leader` and `workspace_leader` retain Super overview/layout and Ctrl workspace selection. This is a transitional grouping, not a final Super/Alt decision. Native variable expansion is documented upstream; the installed Mango parser and live shortcuts still need validation. This is a modifier chord, not a modal prefix sequence or physical key remapper.

## Central activity island

The clock is now a rounded theme-coloured pill. Playing MPRIS metadata, active timers, gaming state, notification summaries and transient output/mic changes appear as adjacent contextual pills, with click-to-open associated pages. Existing notifications still use the same preview/history and banner backend. `panel.island` in desktop.json controls individual sources, clock, date format, pill count, height, spacing and transient duration. `panel.padding`/`spacing` adjust panel geometry. Activity pills respect fullscreen panel visibility and space available between workspace and status groups. No additional process, dependencies or recurring polling; the only new timer runs once for an audio change. Still missing hover expansion, capture/recording/transfer/brightness/battery/privacy and other event sources, and live validation. This is a partial visual improvement, not a full panel replacement.

## Visual design pass

Centred command palette with the demonstrated shorthand prefixes, wider themed display/settings dialogs, unified rounded popup surfaces and outside-click dismissal, a sidebar-based settings dashboard, and an expanded centred now-playing panel. No added packages. The look follows the earlier design's dark palette, pill shapes, compact surfaces and restrained accent; colours continue to follow the selected theme. Rendered visual matching and live controls remain unverified.

## Workspace, capture and recording integration

Workspace snapshots accept the actual Mango clients wrapper; preview and restore unambiguous existing windows on their original monitor using client-ID tagsilent dispatch. Configured presets can select layout before launching. Capture gallery previews images lazily, offers per-file copy, annotation and editable OCR output/language. Recording mode/status is exposed in the island with an activity-only status timer. Replay-save refuses non-replay recordings. Window restoration does not launch arbitrary saved processes or infer identity for duplicate windows; cross-monitor, multi-tag and fresh-session launching still require integration validation. External recording attribution and portal/encoder checks remain open.

## Configurable panel and reversible effects

Panel modules are declared in `panel.groups` left/center/right arrays with independent ordering, optional visibility, monitor filter, workspace names, top/bottom placement and width/height/opacity/radius controls. The exclusive zone remains a full-width strip even for a narrower visual surface. Rules and stackable configured modifiers resolve DND, panel visibility and activity visibility from current app/workspace, network, Bluetooth, timer, time and gaming/fullscreen state; removing a rule/modifier restores the other current settings rather than replaying old snapshots. History is session-only. The rule editor saves validated declarative effects. Additional privileged/destructive/custom action backends and delay/cooldown scheduling are not enabled. Live panel layout and effects require VM validation.

## Audio and privacy

Added on-demand Pulse-compatible per-stream routing with fresh stream/device validation; it uses pactl when installed and does not introduce another audio server. Output volume limits apply to shell controls; external applications and native hardware bindings are not enforcement boundaries. MPRIS supports seeking and repeat where advertised. Privacy indicators use active PipeWire links and remain monitored even when fullscreen hides the panel; app/source attribution is limited to what PipeWire exposes and is not comprehensive direct-device monitoring. No DSP backend was installed or configured. Live microphone/video capture and routing remain to be tested.

## Native screenshot annotation

The capture page now contains a lazy native drawing editor with arrows, rectangles, ellipses, lines, pen, highlighter, text, numbered text, blur region, opaque redaction, crop and undo/redo. ImageMagick (already optional for palette extraction) renders validated normalized operations on the original-resolution screenshot into a new stripped PNG. Originals are not overwritten. Blur/crop are outline previews, and redaction protects only the flattened export, not the separately retained original. Text uses the installed DejaVu Sans font and bounded safe literals. Pixel/drawing limits protect resource use. Actual annotation exports and output pixel checks still require tests against the installed renderer.

## Game, phone and maintenance configuration

Discovered games now have portable per-ID override settings for launch arguments, environment, GameMode, MangoHud presets and FPS limit. Phone shares support multiple selected files, reachable paired-device selection and optional private request metadata (not transfer completion). Recovery reuses the native guarded restore workflow, supports explicit root snapshot requests and committed-config archives to a selected existing directory. Package diagnostics include orphan/cache previews; an optional user timer checks updates weekly and notifies, without automatically upgrading. The timer is disabled until explicitly enabled. No system update, snapshot, backup, package removal or transfer was executed during development. Automatic gaming replay, complete iOS integration, destructive cleanup and verified full backup/rollback remain unvalidated or incomplete.

## Theme preview, app export and wallpapers

The shared style editor has visual terminal and quick-settings previews with typed font size, geometry, opacity, blur and animation controls. Edits remain drafts until the existing native validation and apply transaction. App-theme export produces separate Zed/Brave/GTK3 drafts without touching live app settings; those formats and reload behaviours still require verification. Wallpaper settings may select per-output collections of local files in the installed theme directories with deterministic timed rotation and opt-in animation suspended during fullscreen/gaming. Static images remain default. Suspend is gated by `power.allowSuspend` because the VM resume path previously failed. Display-manager theming, live app-wide adapters and sunrise/sunset scheduling are still incomplete.

## Opt-in automation lifecycle

Rules support bounded activation delay/cooldown using one deadline timer and reversible theme selection alongside DND/panel effects. Theme rules remember the prior theme and do not deliberately override a subsequent manual choice on expiry. A configured startup preset may launch reviewed apps in a selected layout; default disabled. Automatic gaming replay is opt-in and restricted to exact configured game matching; the backend records a systemd invocation ID and stops only the capture it owns. Portal selection may still require interaction; this is not a verified silent recording path. Both automatic workflows are disabled by default. Full display/audio/input/power automation and hardware validation remain incomplete.

## Final source coverage update

Added chord capture and clipboard draft import/export, optional UPower battery and on-demand brightness controls. Battery and suspend default disabled until the relevant backend/hardware is verified. See REQUIREMENTS_STATUS.md for the consolidated checklist and exact remaining limitations. Source-level JavaScript/config checks passed (16), but the latest branch has not run on the VM. No mandatory dependencies added and no automatic privileged actions enabled.
