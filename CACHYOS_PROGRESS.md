# CachyOS / Impasto checkpoint log

Active plan: [CACHYOS_ROADMAP.md](CACHYOS_ROADMAP.md). Individual feature approval is required before stripping. No other removal is authorised by this entry.

## Removal 1/15 — screen-time tracking (2027-01-01)

- User decision: approve; no additional comments.
- Removed dedicated recorder/backend, panel, bar and widget faces, and four exclusive graphics components; removed startup, IPC, module and panel catalogue, keybind, bundled profiles and QML registrations.
- Existing usage-history files are untouched. Legacy desktop-widget and shortcut keys are ignored on read and no longer emitted to the generated keys file. Kept shared application metadata, statistics, calendar, timer and all other services; package manifests unchanged (no exclusive dependency identified).
- Validation: six static regression checks passed; all imported Python and JSON parsed; qmldir targets exist; `bash -n linux/impasto/setup` and `git diff --check` passed.
- Runtime limitation: real Qt/Quickshell and Lua compiler unavailable in the executor; no VM run or RAM improvement measured. Chezmoi/installer migration remains C3, not implemented here. No installer run.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Upstream source check may be run with `bash linux/impasto/setup check` once its check-only prerequisites are present; not an installation. Runtime checks once the shell is deployed: no screen-time menu or binding, its IPC name is rejected, no `screentime.py` process, and stats/calendar/timer/other retained features work. Existing history stays in place.

## Removal 2/15 — virtual machine manager (2027-01-01)

- User decision: approve; no additional comments.
- Removed the dedicated VM service, Quickemu backend and machine panel; removed eager startup, VM activity in collapsed and expanded island, associated controls/settings, shortcut/profile entries, IPC, CLI actions/watch events and autocomplete.
- Old VM activity choices and shortcut descriptions are ignored/normalised while retaining valid choices. Host MachineService, system information, media, timer, recording and all unapproved removal targets remain in source.
- Removed only Impasto's exclusive quickemu and qemu-desktop package requests; no existing VM images/configs, independent virtualisation applications, packages or services were touched. No installers run.
- Validation: 11/11 targeted tests passed (6 previous + 5 new); including CLI help/completion executed without a running shell, source parsing, references and package checks. Bash installer syntax and Git whitespace checks passed. Qt/Quickshell and Lua runtime testing, deployment and memory measurement remain pending.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Once deployed, verify no VM panel or VM CLI commands remain; no vms.py process; the host information page still opens, and existing VMs can be managed in their independent application. Do not remove data or uninstall software in this checkpoint.

## Removal 3/15 — development server manager (2027-01-01)

- User decision: approve; no additional comments.
- Removed ServersPanel, ServersService and servers.py (port discovery and stop backend), the island panel registration and sizing, control-centre/launcher door, panel IPC route, global shortcut, Hyprland binding, bundled profile shortcut entries and exclusive translations.
- Existing control-centre door/top/shortcut-block filtering skips the retired ID; the legacy shortcut description is ignored and no longer exported. No project, running server, development tool, language-server configuration, package manifest or system service was changed. Backend polling previously ran every three seconds only while subscribed; no large idle-memory gain is expected or measured.
- Validation: 15/15 targeted tests passed (11 previous + 4 new), including reference checks, retained development tools and legacy layouts. Bash installer syntax, whitespace and unchanged package/system/editor paths checked. Upstream manifest-driven sync handles deleted unedited files and preserves locally edited files; not executed. Canonical Chezmoi/installer integration remains C3. Qt/Quickshell and Lua runtime unavailable, no installer or deployment run.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Once deployed, the server panel and launcher/control-centre entry must be absent, `impasto panels` must not list servers, the old shortcut must not open it, and independently running projects, package manager and other panels must still function. Do not stop any running server to perform this checkpoint.

## Removal 4/15 — financial markets tracking (2027-01-01)

- User decision: approve; no additional comments. Upstream Markets tracks cryptocurrencies and currency exchange rates (CoinGecko and Frankfurter), not an independent stock-trading application.
- Removed MarketsService, markets.py, MarketsModule and two dedicated analogue/sticker face files; removed the four modern market face blocks, bar and desktop registries, subscriptions, glyph/value/tint/availability branches, settings fields/search terms and exclusive translations. Legacy bar IDs (string or object) and desktop rows are filtered; direct creation of the retired desktop ID is refused. Remaining layout entries retain their fields.
- Shared Sparkline, StatCard, CPU/network charts, other widgets and all independent app/package/system sources unchanged. No package removal, external market requests, deployment, data deletion or installer execution.
- Validation: 20/20 targeted tests passed (15 previous + 5 new), including actual JavaScript evaluation of the two saved-layout normalisers with mixed removed and retained entries (Node.js optional; skip if unavailable), all JSON/Python parsing, registration and source reference checks. Bash installer syntax and Git whitespace checks passed. Shared component and independent app/package/system paths checked unchanged. Qt/Quickshell/Lua runtime and idle RAM remain unverified; canonical deployment migration remains C3.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. After deployment, check market settings and module choices are absent, old bar and desktop layouts open without market widgets, and retained system statistics/network charts render. Existing independent financial applications are untouched.

## Removal 5/15 — GitHub contribution widget (2027-01-01)

- User decision: approve; no additional comments.
- Removed GithubService, github.py public contribution scraper, GithubModule, the three dedicated desktop faces and exclusive ContributionGrid component and palette. Removed registries, settings and search entries, obsolete profile help text and exclusive translations. Removed only the contribution row from the bundled Fuji profile; legacy saved desktop/bar IDs are filtered and cannot be recreated through the desktop add function.
- Git, GitHub CLI, SSH/authentication, repositories, Starship, Neovim Git integration, shared charts, upstream attribution and all other features preserved. No packages, installed data, credentials, system services or independent configuration changed. No installer/deployment run.
- Validation: 24/24 targeted tests passed (20 previous + 4 new), including source/reference, profile and tooling preservation checks and updated executable JavaScript legacy-layout filtering. Bash installer syntax, Git whitespace, unchanged app/package/system/editor/Starship paths checked. Qt/Quickshell/Lua runtime and idle RAM remain unverified; canonical deployment migration remains C3.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Once deployed, verify the contribution widget is absent from settings and the desktop catalogue, the Fuji profile loads its other widgets, and Git/Starship work as before.

## Removal 6/15 — Claude and Codex usage widgets (2027-01-01)

- User decision: approve; no additional comments.
- Removed ClaudeService, CodexService, both usage Python backends, both bar modules, four dedicated themed faces and exclusive brand marks. Removed the six modern face blocks and all associated catalogues, polling, card sizing, glyph/figure/tint, visibility, ring and chip bindings, exclusive translations and search entries. The chip-shape settings preview now uses brightness instead of Claude. Legacy bar/desktop entries are filtered and direct creation of retired IDs is refused.
- No application installations, session data, conversations, authentication files, credentials, usage cache files or other user data accessed or modified. Independent tools, package manifests, shared gauges, stats, media, other widgets and settings remain unchanged. No installers or deployment run.
- Validation: 27/27 tests passed (24 previous + 3 new), including updated executable JavaScript saved-layout checks, reference checks, retained controls, Python/JSON parsing and QML registration paths. Bash installer syntax, Git whitespace and independent app/package/system/editor/Starship paths checked unchanged. Live Qt/Quickshell/Lua runtime and idle RAM remain unverified; canonical deployment migration remains C3.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Once deployed, verify no Claude/Codex usage entries or backend processes, other bar/desktop controls still work and independently installed coding agents are unaffected.

## Removal 7/15 — weather (2027-01-01)

- User decision: approve; no additional comments.
- Removed WeatherService, weather.py, WeatherModule, WeatherCard, WeatherArt and the exclusive analogue sky and themed weather face files; removed four modern faces, weather control-centre/default block, chip/summary bindings, settings (location and temperature units), translations and catalogue entries. Idle island now always uses its existing clock/five-day calendar fallback when no activity is running. Legacy bar/desktop weather IDs are filtered and control-centre normalisation drops the retired block.
- Removed only the weather entries from all three bundled profiles (full JSON comparison against baseline passed). Existing other blocks retain their positions; freed weather space remains available rather than moving other widgets. Removed the exclusive breeze-icons request from Impasto's package manifest only; no package uninstalled, no user data removed, no weather request or installer executed. Clock, calendar, brightness, night light, independent apps and system services preserved.
- Validation: 31/31 targeted tests passed (27 previous + 4 new); executable JavaScript tests for old layouts, control-centre filter and idle/active glance priority; Python/JSON parsing and QML registration checks, Bash installer syntax and whitespace passed. Retained calendar, brightness and night-light source files, independent apps and system paths checked unchanged. Qt/Quickshell/Lua runtime and idle RAM remain unverified; canonical deployment migration remains C3.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Once deployed, confirm no weather card/polling/settings, idle clock and five-day date view, active media/timer priority, preserved calendar and display controls.

## Removal 8/15 — camera effects and gestures (2027-01-01)

- User decision: approve; no additional comments.
- Removed CameraService, CameraPanel, camera.py and the two bundled effects-preview images, eager startup, island/launcher/control-centre/IPC routes, shortcut and profile entries, effect settings and translations, and the effects-only camera photo path. The capture filename setting now describes screenshots and recordings. Removed the effects installer verb, automatic extra, model download, virtual-device provisioning and effects-only package requests. Kept Qt Multimedia and FFmpeg backend for animated wallpaper previews (not yet approved for removal), v4l-utils and the independent Howdy setup.
- The privacy backend remains active and no longer excludes arbitrary processes whose command contains camera.py; camera, microphone and screen indicators remain unchanged. Existing camera photos, user models, installed packages/modules, virtual camera configuration, independent apps and running processes were not touched. Explicit upstream uninstall retains its existing cleanup of the two named Impasto-specific module config files; install/update does not touch them and no installer/uninstaller was run. Existing full Impasto installations may retain their legacy device/options until separately migrated; fresh setup no longer provisions them.
- Validation: 36/36 targeted checks passed (31 previous + 5 new), including mocked independent webcam-holder detection (no real device opened), installer routing, retained face/password/privacy/Qt Multimedia paths, Python/JSON parsing and QML registration. The ir_camera and verb_face functions compared byte-identical, as did FaceService, LockService, PrivacyService, SessionSection, AppearancePanel and all system/PAM files. Bash installer syntax and whitespace checked. Actual face unlock, webcam use, Qt/Quickshell/Lua runtime and idle RAM are unverified; canonical deployment migration remains C3.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. After deployment confirm removed effects panel/shortcut and no effects backend, verify ordinary webcam independently, camera privacy indicator, password unlock and (only on appropriate IR hardware) Howdy; preserve existing settings and data.
