# Plugin approach — feature and dependency audit
Date: 2026-12-16. Baseline: e78216175f0e4b38e026e24016438825559e8518. Target: private personal dotfiles; not a distribution.

## Decision and status
Select MangoWM + Noctalia v5.8 as the first **integration candidate**, not a claim of a working tested desktop. Noctalia v5 is a native C++/OpenGL ES shell with Luau plugins, not the Quickshell v4 release. Official Mango integration documents native IPC and layer rules. Prefer built-ins, then one reviewed plugin, then an existing standalone app, then minimal glue. Do not install the old shell or run two owners of a protocol/service. Preserve the old branches and valuable personal config data. Start from a clean implementation tree when integration begins. No package installation, hardware test, benchmark or source-wide plugin security review was performed during this audit.

Status vocabulary: D = documented upstream capability, still needs live acceptance; P = partial match or configuration/glue required; H = hold pending source/permissions/hardware review; G = gap, no suitable verified implementation; O = optional only, not core. This is a completed candidate-selection/documentation audit, not a completed transitive dependency lock or security audit. Candidate plugin versions are catalogue observations, not installation pins; resolve an exact upstream revision, manifest, license, API compatibility and executable capabilities before enabling.

## 1. Foundation alternatives
| Candidate | Decision | Evidence / consequence |
|---|---|---|
| MangoWM 0.19.15-1 | Select | Arch Extra, GPL-3.0-or-later; existing preference, current stable package; no switch of kernel required. |
| Noctalia 5.8.0-1 | Select | Arch Extra, MIT, native shell, Mango adapter; provides launcher, bar/dock, wallpaper, settings, widgets, notification and media services, lock and idle handling. |
| Impasto | Visual reference / fallback experiment | GPL-3.0; Quickshell and Hyprland-specific integration. Its installer even in shell-only mode installs Hyprland configuration. Do not run beside Noctalia. If exact notch is essential and cannot be configured, compare an isolated Impasto/Hyprland session before deciding to port a small component. |
| Vicinae | O | Mango quickstart available; second launcher, Qt stack and extensions' Node runtime would duplicate base facilities. Only switch if measurable workflow gap; do not run both permanently. |
| Walker + Elephant | O | Alternative provider architecture from earlier discussion; no version-specific dependency/API audit performed here because native launcher chosen first. |
| Matugen / Wallust | O | External palette generation only if native wallpaper scheme cannot match desired dominant colours. No duplicate wallpaper daemon or custom C theme engine in base. |
| Quickshell | Exclude | Prior custom shell and Noctalia v4 not needed for v5; retained in old branches. |
| KDE/GNOME complete DE | Exclude | Avoid additional complete desktop environment; use app-specific dependencies as needed. |

Primary evidence:
- https://archlinux.org/packages/extra/x86_64/mangowm/
- https://archlinux.org/packages/extra/x86_64/noctalia/
- https://github.com/noctalia-dev/noctalia
- https://docs.noctalia.dev/noctalia/v5.8.0/getting-started/installation/
- https://docs.noctalia.dev/noctalia/v5.8.0/compositor-settings/mango/
- https://github.com/andreumassanet/impasto
- https://docs.vicinae.com/quickstart/mango
- https://docs.vicinae.com/install/linux

## 2. Requirements coverage (no live passes claimed)
| Area | Selected implementation and coverage | Status / gap |
|---|---|---|
| Panel | Native Noctalia configurable capsules, grouped widgets, dock disabled by default, clock, workspace indicators, tray and system status | D/P: centre cluster feasible to configure; exact attached morphing Impasto notch, side bubbles and activity arbitration not verified. |
| Workspaces | Mango 9 tags; native Noctalia workspace and focused-app display, Mango overview | P: 4 normally visible, jump labels, named presets, grid of all nine, layout restoration and gestures need config/runtime verification. |
| Windows | Mango focus/move/resize, tiling, floating, fullscreen and overview | P: selected master/dwindle/scroll/grid/monocle/deck/floating layouts, scratchpads, grouping and custom templates need version-specific checks; no new WM. |
| Animation | Mango window effects and Noctalia shell motion | P: 150ms intent, zoom/fade and horizontal slide, 80% opacity/5px radius/1px gaps/no shadows; Noctalia docs require layer_animations=0 to avoid double animation. Per-surface blur and exact curve not verified. |
| Dynamic island | Noctalia bar widgets + attached/floating panel configuration | P/G: real morphing single notch and all 16 activity types not demonstrated; do not claim plugin exists. Impasto reference only. |
| Launcher | Native providers (apps, calculator, emoji, wallpaper, windows, session, panels), global/prefix search, ranking, custom dmenu and plugin providers | D/P: centred layout, history and usage; direct settings mutation, all twenty providers, contextual actions/previews and left-hand key scheme need per-provider validation. |
| Settings | Native full settings and IPC; use dmenu/plugin commands for common adjustments | D/P: no dedicated quick settings required; native control centre may be retained as a backend on-demand panel. Full per-setting search and deep links, source inspector, remote edits, undo/rollback, conflict detection and complete category coverage unverified. |
| Themes | Native wallpaper/custom/community palettes, standard ANSI hues, built-in and user templates, icon tint | D/P: default wallpaper palette and dark, fixed alternative and manual regenerate, no transition default; native Material extraction may not equal desired dominant colour fidelity. Template IDs and outputs for installed apps to verify, particularly Brave/Zed/Yazi/Steam; support not universal. |
| Notifications | Built-in daemon, history, filtering, urgency/actions, DND | D/P: 30 days (720h) and 4s ordinary timeout to verify; encrypted persistent history needs local key provision; internal shell/plugin toasts not persisted except calendar reminders; island geometry, search provider, snooze/inline reply/grouping and critical persistence test. |
| Media | Native MPRIS, artwork, player selection/control, seek, repeat/shuffle; official lyrics | D/P: immersive four views, mirrored spectrum, artwork accents and lock screen lyrics not verified. Lyrics depend on matching metadata or local LRC. |
| Audio | Native PipeWire/WirePlumber controls and mixer | D/P: route/device switching and per-app volume verify; optional EasyEffects for headphone EQ/noise suppression, qpwgraph for advanced patchbay; latency and per-game profiles require hardware and policy tests. |
| Desktop widgets | Native bottom-layer widget editor (clock/calendar/media/weather/sticker/visualiser/sysmon etc.) | D/P: free/grid placement, monitor mapping, hidden rendering; exact Modern/Analogue/Sticker variants, tasks/photos/GitHub/AI widget coverage and suspend behaviour require checks. |
| Productivity | Native calculator (libqalculate), Unicode, clipboard, calendar; optional Notes, Timer, task and file providers | D/P: engineering expression correctness, history search, pinned images, privacy and snippets; use optional text expansion tool only when required. |
| Capture | Native screenshot/annotation; optional OCR/pixel tools and recorder | D/P: window capture uses compositor protocols; region fallback possible; scrolling screenshots and screenshot pinning unverified. No network uploads by default. |
| Keyboard | Mango direct bindings and mode configuration; candidate Keymap plugin | P: preserve existing safe keymap as temporary reference, remove old quickshell IPC, final directional cluster/leader undecided, 300ms hints, editor conflict checking and device remap require testing. |
| Automation | Native IPC/hooks, systemd user timers/event triggers, thin reviewed glue | P/G: no verified complete visual conditional automation engine. Avoid unrestricted script execution or process killing. Normal/Gaming/Custom state restoration and event ownership need tests. |
| Games | Native launcher provider candidate plus independent Lutris/Steam apps, optional Heroic | D/P: do not recreate stores or game manager. Emulator/custom games via desktop entries; per-game settings in existing apps, not separate desktop feature. |
| Controller | Community Gamepad Display | H/P: live display and battery; no bar entry, latest-used pad only in widget; simultaneous controllers and adjacent battery bubble not matched; permissions and background processes reviewed below. |
| Performance | Native sysmon; optional MangoHud for benchmark only | O: no HUD layout selected; no default overlay. Do not install a performance daemon until benchmark need established. |
| Recording | Official Screen Recorder backed by GPU Screen Recorder vs Steam recording | D/P/H: 120s AV1/60fps/10Mbps and separate mic audio not verified; only one active recorder; no always-running replay encoder by default. |
| Login/lock | Compare greetd + Noctalia Greeter with existing SDDM; native Noctalia lock first, Hyprlock fallback | D/H: themed lock, media, fingerprint/PAM and lock-before-sleep documented; test correct/incorrect passwords, resume, multi-output and crash security before relying on it; no PAM changes in audit. Plymouth opt-in machine-local boot work. |
| Idle/session | Native idle and session commands, logind | D/P: 10min lock, 15min display-off, no auto suspend; games/video/recording inhibition; automatic previous application/workspace restoration remains gap, app-specific state possible. |
| Applications | Independent modules selected in a single role manifest; Yazi primary, optional graphical manager | P: Brave, Zed, Foot, Zsh, Yazi, mpv; preserve alternatives. File association and portal integration; undecided viewer/office roles must not install extras. |
| Maintenance/storage | Existing distro tools, on-demand diagnostics, optional storage integrations | P: no OS installer, ISO, package repo, release channels or distro-level maintenance framework. Hardware/config differences stay local. |
| Sync/portability | Git + Chezmoi + native shell export and validation | D/P: native GUI override export supports sync; capture, merge, apply and stale GUI overrides require explicit integration and tests. |

Documentation:
- https://docs.noctalia.dev/noctalia/v5.8.0/bar/
- https://docs.noctalia.dev/noctalia/v5.8.0/configuration/panels/
- https://docs.noctalia.dev/noctalia/v5.8.0/launcher/
- https://docs.noctalia.dev/noctalia/v5.8.0/theming/
- https://docs.noctalia.dev/noctalia/v5.8.0/theming/app-theming/
- https://docs.noctalia.dev/noctalia/services/notifications/
- https://docs.noctalia.dev/noctalia/v5.8.0/desktop/widgets/
- https://docs.noctalia.dev/noctalia/v5.8.0/desktop/screenshots/
- https://docs.noctalia.dev/noctalia/v5.8.0/services/system-monitor/
- https://docs.noctalia.dev/noctalia/v5.8.0/lockscreen/
- https://docs.noctalia.dev/noctalia/v5.8.0/desktop/session-menu/
- https://docs.noctalia.dev/noctalia/v5.8.0/getting-started/faq/

## 3. Plugin shortlist and marginal dependencies
All disabled until exact manifest/revision/license/capabilities reviewed, then enable one at a time; no arbitrary remote code or broad privilege grants. Official plugins are preferred but not automatically trusted. Catalogue describes 15 official plugins and hundreds of community entries; install only those below as needed, not whole catalogue.

| Plugin / tool | Decision | Dependency and runtime notes |
|---|---|---|
| noctalia/notes (catalogue 1.4.0) | first pass candidate | Plain files, launcher /nt; documented optional watch poll, disable if unnecessary. Data outside config repo unless user explicitly selects note sync. |
| noctalia/timer (1.5.1) | first pass candidate | Single shared Luau headless countdown; no additional external executable identified in docs. Not a full Pomodoro implementation. |
| noctalia/lyrics (1.3.0) | first pass candidate | Shared MPRIS state, local LRC and remote providers; online requests disclose track metadata. No external lyrics daemon identified. Lock screen integration not confirmed. |
| alexander/game-launcher (1.7.6, API 43) | conditional | Requires xdg-utils and gcc/cc; compiles a C scanner on first use. Native provider /g, Steam/Lutris/Heroic; prefer pre-reviewed build rather than silent first-run compilation. No game store credentials in repo. |
| nightwatch75/file-search (1.0.2 catalogue) | conditional | fzf, rg or grep; optional ncdu/jq disk-analysis path; avoid whole-disk scans, default home/project scope; plugin docs warn of transient high RAM during Space scans. Compare small fd/rg provider before enabling full plugin. |
| tylorismusic/gamepad-display (1.3.0, API >=17) | hold | Python 3 standard library, evdev access, two headless services; optional ds4u, busctl and HID access. Do not add user to broad input group or allow access to unrelated keyboards. Verify narrow seat ACL and idle cost. No bar battery widget, latest active controller displayed. |
| noctalia/screen_recorder | conditional | Official service stays loaded, launches gpu-screen-recorder when recording/replay requested. Native Arch package available; compare Steam recording. Hardware and codec acceptance test. |
| alexander/screen-toolkit (2.2.0) | hold / selectively replace | Native capture/annotation, OCR tesseract + language data, ImageMagick for image processing; many other optional commands (zbar, qrencode, curl/jq uploads, ffmpeg, multiple recorders). Mango window snapping falls back to region. Prefer native screenshot and local OCR/picker; disable upload paths, no extra recorders by default. |
| Keymap community plugin | hold | Search/editor documented; check Mango source syntax and conflict handling, API/manifest and license before enable. |
| To Do / Task Warrior, Pomodoro Timer, Theme Switcher, Git/AI widgets | candidate discovery only | Listed in catalogue; versions, dependencies, data model, source licenses and compatibility not established. Not part of first install. |
| EasyEffects, qpwgraph, Espanso, keyd/xremap, MangoHud, ProtonUp-Qt, Ludusavi, Heroic | optional standalone | Install only for chosen distinct functions. Package/permissions/compatibility audit needed when enabled; not core. |

Plugin evidence:
- https://noctalia.dev/plugins
- https://docs.noctalia.dev/noctalia/v5.8.0/plugins/
- https://docs.noctalia.dev/noctalia/v5.8.0/plugins/official-plugins/
- https://docs.noctalia.dev/noctalia/v5.8.0/plugins/development/plugin-api/
- https://noctalia.dev/plugins/official/notes
- https://noctalia.dev/plugins/official/timer
- https://noctalia.dev/plugins/official/lyrics
- https://noctalia.dev/plugins/community/game-launcher
- https://noctalia.dev/plugins/community/file-search
- https://noctalia.dev/plugins/community/gamepad-display
- https://noctalia.dev/plugins/community/screen-toolkit
- https://noctalia.dev/plugins/community/keymap

## 4. Arch dependency audit
Package metadata observed on 2026-12-16. Do not confuse download/installed package size with runtime RSS or entire dependency closure. Arch packages resolve dependencies automatically; don't list all libraries as explicit selections.

| Package | Version | Package size | Installed size | Direct runtime dependencies | License |
|---|---|---|---|---|---|
| noctalia | 5.8.0-1 | 14.6 MB | 38.1 MB | 33 (42 entries including optional/build/check) | MIT |
| mangowm | 0.19.15-1 | 342.1 KB | 806.5 KB | 20 (21 including make) | GPL-3.0-or-later |

Noctalia direct runtime deps: bash, cairo, curl, fontconfig, freetype2, git, glib2, glibc, harfbuzz, hicolor-icon-theme, jemalloc, libgcc, libglvnd, libical, libjxl, libpipewire, libqalculate, librsvg, libsecret, libsndfile, libsodium, libstdc++, libwebp, libwireplumber, libxkbcommon, libxml2, md4c, pam, pango, polkit, sdbus-cpp, tomlplusplus, wayland.
Optional: ddcutil, power-profiles-daemon, upower. Build-only: meson, nlohmann-json, stb, wayland-protocols. Check-only: pipewire, ttf-dejavu. PipeWire daemon itself is still a functional audio requirement, distinct from linking its library.
Mango direct runtime deps: cairo, cjson, glib2, glibc, libdisplay-info, libdrm, libinput, libliftoff, libxcb, libxkbcommon, pango, pcre2, pixman, scenefx, seatd, wayland, wayland-protocols, wlroots0.20, xcb-util-wm, xorg-xwayland. Build-only: meson.
Six direct shared libraries: cairo, glib2, glibc, libxkbcommon, pango, wayland. 47 distinct direct runtime dependency names across the two packages, before transitive closure and base system overlap. No Qt/GTK shell runtime needed, though GTK/Qt apps and portal chooser may independently require them.

### Explicit package groups (proposed; not an installation script)
- Base selected desktop: mangowm, noctalia, git, chezmoi, a suitable font/icon theme. Respect existing distro graphics stack; do not change drivers/kernel.
- Session functionality: pipewire, pipewire-pulse, wireplumber, NetworkManager, bluez/bluez-utils if Bluetooth desired, upower if battery desired, xdg-utils, xdg-desktop-portal plus appropriate wlroots/GTK backend for screenshot/screencast/file chooser. Package names/service policy to verify on target, no duplicate network/audio/portal owners. Secret Service/keyring or locally provisioned encryption key for persistent private history. Do not sync key or history DB.
- Selected apps: brave (existing Arch module uses AUR brave-bin; review PKGBUILD), zed, foot, zsh, yazi, mpv. Include user-selected tmux and shell tools only if selected. Fonts, zsh plugins, zoxide, fzf, starship and eza are required only if preserved config references them.
- Feature-gated: gpu-screen-recorder (Arch Extra 6.2.1-1 observed), tesseract + tesseract-data-eng for OCR, gcc only for selected game provider/build, Python only for selected controller integration, fd/rg/fzf for file search, optional audio processing, game clients and greeter. No default Flatpak, AUR helper or compositor-specific tool unless necessary.
- Not selected for core: quickshell, second notification daemon, cliphist, separate calculator binary, external wallpaper daemon, second visualiser, extra idle daemon, separate screenshot GUI, second launcher, duplicate DSP/recorders. This is an exclusion from the **new plan**, not a command to uninstall from an existing machine.
- Verify package names/versions with target package manager. On Arch use pacman -Si, pacman -Q, pacman -Qe, pacman -Qdt, and pacman -Sp --needed (current consistent package DB, no partial upgrades) to compare target transaction and installed inventory; use pactree if pacman-contrib is already available. Distinguish optional/build/check deps from runtime; measure disk delta and PSS/CPU/GPU instead of counting packages. No host package database is accessible here.

Additional package evidence:
- https://archlinux.org/packages/extra/x86_64/gpu-screen-recorder/
- https://archlinux.org/packages/extra/x86_64/tesseract/

## 5. Portability and GUI sync
Noctalia provides a documented merged user-config export:
    noctalia config export --credentials omit > /path/to/reviewed-export.toml
    noctalia config validate /path/to/reviewed-export.toml
GUI overrides live in XDG state and take precedence over handwritten config; simply symlinking config.toml does not sync GUI edits. Export to a temporary file, review for secrets (omit does not catch tokens in commands), separate machine-specific fields such as connector names and wallpaper absolute paths, compare diff, then commit only approved portable fields. On receiving machine reconcile relevant overrides so they don't mask incoming edits; never delete whole state. Keep credentials, notes, history, artwork caches, generated output, private recordings, SSH keys and device-local data outside Git. Use Git fast-forward/conflict review; do not force-reset or overwrite unsaved edits.

Noctalia ships Mango and Foot theme templates; its template engine can write includes into writable configs, so avoid competing ownership with Chezmoi. Maintain one intentional include and keep generated files outside tracked source. Existing Zed module contains only config README, Brave only installer, and Yazi's existing theme integration requires the legacy C engine; do not pretend those modules contain full portable settings. Foot config currently includes old theme.ini only; zsh config includes Arch paths and old helper aliases. Extract reviewed personal inputs, adapt or replace these legacy references rather than reusing old shell code.

Use linux/ for desktop/system, apps/<name>/ for all independent app config including inactive alternatives, hardware/ for reusable device profiles, machines/ for local overrides, one defaults.toml for roles and optional selections. Initial target Arch; Fedora 44+ has Noctalia packages per docs; Mango, app and portal availability on Fedora/Debian/others must be separately checked. A compatible distro is the portability promise, not every distro regardless of dependencies.

Sources:
- https://docs.noctalia.dev/noctalia/v5.8.0/configuration/
- https://docs.noctalia.dev/noctalia/v5.8.0/theming/app-theming/
- https://docs.noctalia.dev/noctalia/v5.8.0/getting-started/installation/

## 6. Integration gate and benchmark plan
First clean-tree commit should retain reviewed personal app/hardware/theme inputs (old branches untouched); replace old Linux shell and scripts rather than copy them. No automatic package removal. Create manifests, a read-only install plan and role resolution; then native Noctalia/Mango config and safe session test in fresh VM. Keep existing working login and recovery route until native lock verified. Capture baseline with no optional plugin, then add each plugin independently. Verify startup, 9 workspaces, centered launcher, bar layout, wallpaper/theme switching, clipboard/notification, settings, audio, portal and lock. Test GUI config change on checkout A, export and review, sync to B, change back, conflict handling. Then test physical NVIDIA and controller hardware and gaming/replay overhead. Measure PSS, CPU time/wakeups, GPU/VRAM, launch/search latency, frame times and installed footprint with repeatable conditions; no invented performance claims. Only extract/rewrite a component in C/Rust when measured benefit justifies maintenance and loss of upstream features. Keep feature-equivalence tests and compare on separate optimisation branch.

Blocking decisions: exact central notch vs native capsule approximation, dominant palette fidelity, live Mango protocol/lock behavior, plugin-specific source/license and permission review, package closure on target, session restore and remaining feature gaps. No full-feature claim or percentage coverage is justified before these checks. This audit authorises candidate integration, not installation of every optional package.
