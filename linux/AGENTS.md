# AGENTS.md — Linux configuration project

## Mission

Build a minimal, fast, coherent and reproducible Arch-based Linux desktop, initially in an Arch VM and ultimately suitable for deployment on physical hardware. The user wants to choose every major component, avoid unnecessary preinstalled software, and retain the gaming performance advantages of CachyOS where appropriate. Do not treat migration to physical hardware or a custom distribution as already approved or completed.

## Primary design requirements

Treat the following as equal, first-class requirements for every architectural decision, not optional polish to add later. The goal is a desktop that is lightweight, exceptionally responsive, visually coherent and personally configurable, while remaining practical for engineering work, programming and gaming.

### 1. Resource efficiency

- Minimise idle CPU and GPU activity, resident RAM, VRAM, disk footprint, background processes, unnecessary dependencies and wakeups. Prefer shared system libraries, native utilities, consolidated services and event-driven IPC where they provide a measurable benefit. Avoid redundant polling, repeated process spawning, multiple daemons for the same role and unnecessarily heavy runtime stacks. Keep the existing native C theme engine.
- Preserve gaming performance: avoid persistent background workloads, unnecessary compositing work and overlays; check fullscreen behaviour and performance on the eventual physical target. Provide configurable reduced-effects options for blur, transparency, animations and similar GPU costs rather than removing all visual effects by default.
- Measure before and after substantial changes when practical (idle CPU, memory, process count, GPU/VRAM where supported, startup latency and interaction latency). Use comparable conditions and distinguish VM results from bare-metal results. Do not invent measurements or enforce arbitrary resource budgets without a baseline. Use existing diagnostic tools where possible; do not install permanent monitoring services merely to benchmark.
- Choose the lightest maintainable implementation that satisfies the requested functionality. Do not sacrifice security, correctness, accessibility, stability or important usability to save negligible resources. Discuss material resource/appearance trade-offs with the user.

### 2. Workflow efficiency

- Optimise frequently repeated tasks for minimum time, keystrokes, pointer movement and context switching. Prioritise keyboard-first navigation, a fast searchable launcher, workspace/window management, intuitive and consistent shortcuts, rapid application launching, and easy access to common system controls. Keep mouse interaction available and avoid requiring complex modal sequences where a simpler binding is more effective.
- Make interactions immediate and coordinated. Theme switches should update wallpaper, shell, borders and supported existing applications together, without unnecessary restarts or perceptible watcher delays. Measure actual end-to-end latency, not just command execution time.
- Keep the desktop unobtrusive for programming, university work, CAD, music production and gaming. Avoid unnecessary panels, notifications or distractions; make shortcuts and workflow features configurable. Ask the user about genuinely consequential workflow choices rather than arbitrarily imposing a new keyboard layout or replacing working tools.

### 3. Visual quality

- Treat appearance as a core deliverable, not a secondary concern. Aim for a polished, coherent and intentionally designed desktop: consistent typography, visual hierarchy, spacing, alignment, icons, surfaces, contrast, restrained accents, borders and effects. Prefer a compact, minimal dark aesthetic by default, but do not make that aesthetic an unchangeable limitation.
- Preserve the identity of each wallpaper-based theme. Ensure readable text and visible focus/selection/error states across palettes. Use subtle effects where they improve appearance and remain responsive. Avoid gratuitous decoration and mismatched application defaults.
- Validate the actual rendered desktop, including normal and narrow screen sizes, popup positioning, overflow and multiple monitors where available. Do not present a mockup as proof that the implementation matches it. Request only the visual checks that cannot be performed directly.

### 4. Complete customisability and system-wide theming

- Make the shared theme system the single source of truth for appearance across the desktop and every installed application that exposes suitable theming interfaces. The chosen wallpaper/palette should carry through the compositor, desktop shell, launcher, notifications, terminal, shell prompt, lock screen, GTK/Qt applications, file manager, editor/IDE, browser chrome and other relevant applications where supported. Extend integrations as applications are introduced; do not install new applications merely to demonstrate theme coverage.
- Prefer live, coordinated updates using supported APIs, configuration includes, runtime protocols and application-native themes. For applications that only load themes at startup or cannot be fully themed, explain the limitation and provide the closest supported integration without killing sessions or relying on fragile unsupported hacks. Webpage content, proprietary UI and game interfaces may not be controllable; distinguish those limitations from application chrome.
- Keep colours in palette files and common visual parameters in shared style files. Support user-controlled fonts/sizes, geometry, spacing, opacity, effects, animations, icons/cursor choices, panel and widget layout, and keybindings through clear declarative settings where practical. Use application adapters/templates for format differences and explicit per-app overrides where genuinely necessary. Do not duplicate hardcoded theme values or make the user edit C/QML in multiple places for a routine appearance change. Keep behaviour and styling distinct.
- Make adding a theme, adjusting global styling, changing a shortcut or enabling/disabling a desktop feature straightforward and reproducible. Preserve existing theme assets and schema compatibility. Document which settings are global, theme-specific, app-specific or machine-specific. Do not invent abstractions for settings that are not yet needed.
- Keep independent application configuration projects independent where appropriate (e.g. the user's editor setup). Integrate theme values using supported adapters/includes or a documented interface instead of absorbing unrelated projects or overwriting their configuration without permission.
- When implementing features, consider their resource cost, workflow benefit, visual consistency and configurability together. Report important compromises and verify that the resulting desktop actually fulfils the requested behaviour.

## Implementation approach

Act as an implementation agent, not merely a tutor: inspect the actual repository and system, make the requested changes directly, run relevant tests, fix failures, and report the results. Prefer completing a whole coherent feature in one pass over asking the user to perform many small edits. Keep the system usable throughout.

## Environment and scope

- Development target: Arch Linux VM, user `eillcon`, repository `~/Projects/configs/linux`.
- Host: CachyOS desktop, KDE Plasma/Wayland; Zed runs on the host and connects to the VM over SSH (`archvm`). Work in the VM, not on the host, unless explicitly requested.
- VM: libvirt/QEMU user session, domain previously named `archlinux`. SSH alias forwards host `127.0.0.1:2222` to guest port 22. Persistent forwarding via `passt` was proposed; verify rather than assume it is working across a full VM shutdown/start.
- Editor: Zed remote SSH; user does not want to use Nano for routine editing.
- Shell: Zsh, with modular aliases and functions, Starship, zoxide and fzf integrations. `~/.local/bin` is on PATH. Common aliases include `cma` (`chezmoi apply`) and `cme` (`chezmoi edit`); use full commands in scripts.
- Window manager: MangoWC (package observed as `mangowm`). Wayland, tiling, UK keyboard layout (`gb`).
- Desktop shell: Quickshell; terminal: Foot; lock screen: Hyprlock. Keep one tool per role where practical.
- Main physical PC (future target, not the VM): Intel i5-14400F, NVIDIA RTX 4060 Ti, 32 GiB DDR5, 1 TB NVMe. Do not assume VM graphics/network/input behaviour represents bare metal.

## Repository organisation

The last confirmed layout, extended by subsequent setup scripts, is broadly:

```text
linux/
├── AGENTS.md
├── chezmoi/                    # Chezmoi source root (verify with chezmoi source-path)
│   ├── .chezmoiignore
│   ├── dot_zshrc
│   └── dot_config/
│       ├── zsh/
│       │   ├── aliases.zsh
│       │   └── functions.zsh
│       ├── mango/
│       │   └── config.conf
│       ├── foot/
│       │   └── foot.ini        # check current generated/static ownership
│       ├── quickshell/         # shell.qml, components, etc.; inspect actual files
│       └── themes/
│           ├── style.toml
│           ├── f40/
│           │   ├── palette.toml
│           │   └── wallpaper.webp
│           ├── iss/
│           │   ├── palette.toml
│           │   └── wallpaper.webp
│           ├── pantheon/
│           │   ├── palette.toml
│           │   └── wallpaper.webp
│           └── templates/      # application-specific rendering templates
├── packages/
│   ├── aur.txt
│   ├── installed.txt
│   └── native.txt
└── theme-engine/
    ├── theme.c
    └── Makefile
```

The tree is a guide, not an exhaustive inventory. Inspect the actual files first. Keep `theme-engine/` outside the Chezmoi source root, as it is program source, not a home-directory configuration. Keep Linux-specific configuration here. Independent applications belong in sibling modules at the repository root (for example `zed/`, `brave/` and `ai/`), with their own installation instructions and configuration ownership. Do not make these applications required by the Linux bootstrap. Do not absorb independent application settings or create duplicate configuration owners.

### Ownership and reproducibility

- Chezmoi owns declarative source files and deploys theme source assets and templates as real files. Bootstrap and link-configs.sh link compatible static desktop files into the checkout. Do not use a global Chezmoi apply or symlink mode; use targeted copy deployment for the theme files and the link helper for static configuration.
- The native theme engine owns generated runtime appearance files. Establish exactly which paths it writes; avoid having Chezmoi also overwrite those same files. Use static config includes where supported (e.g. Mango's generated `theme.conf`). If an app needs its entire config generated, keep its complete source template in the repository and exclude the generated output from conflicting management.
- Edit source files, not just deployed copies. Verify `chezmoi diff` and apply the intended targets. Do not use `chezmoi re-add` indiscriminately to import generated output.
- Keep runtime state, compiled binaries, logs, caches, user credentials, machine-specific secrets and temporary backups out of Git. Inspect existing ignore rules before adding them. The installed theme executable is `~/.local/bin/theme`.
- Keep package manifests accurate; distinguish explicitly required packages, AUR packages and observed installed-package inventory. Avoid replacing a curated manifest with a blind full package dump. Record any new required dependencies (including `qt6-imageformats` for WebP support).
- Aim for a documented, idempotent installation/bootstrap process on a clean VM. Do not claim reproducibility until tested. Do not change the host, partition disks, remove the existing OS, or install a custom kernel without explicit approval.

## User preferences and design principles

- Minimalism with useful functionality, not minimalism for its own sake. Avoid redundant terminals, launchers, bars, browsers, package stacks and daemons. Follow all four primary design requirements above; a visually attractive feature should not impose avoidable idle hardware costs, and an efficient implementation should not unnecessarily compromise appearance or workflow.
- Fast, responsive interaction; keyboard-driven workflow wherever practical. Use direct event-driven updates rather than polling when reliable event interfaces exist. Measure real bottlenecks before optimising.
- Cohesive desktop appearance: compact top panel, dark surfaces, restrained accents, small gaps, subtle blur and transparency, modest rounded corners. No gratuitous decoration or inconsistent app-specific styling.
- The user wants to select a wallpaper/theme and have the whole desktop change coherently, including existing windows where the app permits it. Do not unnecessarily restart applications or disrupt existing terminal sessions.
- Preserve existing keybindings, layout choices and working functionality unless the request requires changing them. Check for collisions. The desired application launcher shortcut is Super alone; Alt+Space was the earlier launcher shortcut. Do not let a Super-alone binding unintentionally fire after other Super combinations.
- Prefer concise explanations and concrete actions. Do not guess about system state, command syntax or APIs; inspect installed versions, local help/man pages and matching upstream docs. State uncertainty and limitations explicitly. Avoid emoji and unnecessary verbosity.

## Central theme system

### Data model

Theme sources live in `~/.config/themes` after deployment. Honour `XDG_CONFIG_HOME` where supported. Shared appearance and theme-specific colours must remain distinct.

`style.toml` (values last confirmed):

```toml
[typography]
interface_font = "Noto Sans"
monospace_font = "JetBrainsMono Nerd Font"
interface_size = 10
terminal_size = 10
editor_size = 10

[geometry]
gap = 2
padding = 10
corner_radius = 2
border_width = 1

[effects]
background_opacity = 0.8
blur = true
shadows = false

[animations]
enabled = true
duration_ms = 150
```

Every `palette.toml` has root-level `name` and `wallpaper` (relative filename `wallpaper.webp`), a `[colors]` table and a `[semantic]` table. Preserve consistent keys across themes. The original palettes are:

| Key | Pantheon | F40 | ISS |
|---|---|---|---|
| `colors.background` | `#141414` | `#171714` | `#121820` |
| `colors.surface` | `#242424` | `#25241F` | `#202A35` |
| `colors.foreground` | `#E8E8E8` | `#E6E2D6` | `#E4EAF0` |
| `colors.accent` | `#C4C4C4` | `#E36C4B` | `#8EADCD` |
| `colors.muted` | `#929292` | `#A5AB9A` | `#9AA8B8` |
| `semantic.error` | `#E18484` | `#F08181` | `#E58F91` |
| `semantic.warning` | `#D9BC80` | `#E7BD76` | `#E1BA82` |
| `semantic.success` | `#9DBB9B` | `#A5C398` | `#9DC7B1` |
| `semantic.info` | `#9BB7CE` | `#9CBFC6` | `#9CBDE0` |

Pantheon: monochrome classical architecture; F40: muted motorsport red and sage; ISS: cool orbital blue-grey. Keep original wallpaper assets. These are historical design values; current repository files take precedence. Verify installed font family names rather than blindly normalising them (Foot previously used `JetBrainsMono Nerd Font Mono`).

### Native C engine

The user explicitly chose C over Python and prefers a single source file. Keep `theme.c` as one well-organised C17 file with logical functions; do not split it into modules or introduce libraries without a demonstrated need. The existing restricted TOML parser handles the project's simple schema, not all TOML. Maintain its documented limits or improve validation safely; do not claim full TOML compliance.

Existing CLI contract:

```sh
theme list
theme show f40
theme render f40 [FILE]   # stdin if omitted
theme apply f40
theme current
theme reload
```

Templates use `{{ colors.accent }}`, `{{ geometry.gap }}` and similar placeholders. Existing modifiers include `:rgb` (strip the leading `#` for RGB hex) and `:bool` (true/false to 1/0); e.g. Mango RGBA `0x{{ colors.accent:rgb }}ff`. Inspect any additional modifiers already implemented. These are runtime templates, not Chezmoi Go templates: avoid `.tmpl` on them.

Integrations so far include Mango, Foot, Starship, Quickshell and Hyprlock. Retain CLI compatibility and avoid rewriting the working theme engine for unrelated panel issues. Validate selected theme names, paths, values and templates; stage output before replacing live files; do not truncate a working config on a render failure. Where practical, publish active-theme state only after configuration generation succeeds. Report partial failures honestly. Preserve correct file permissions.

Live Foot recolouring currently uses OSC sequences to update running terminals. The user reports theme switching now works. Inspect the implementation before changing it; do not send arbitrary data to other terminal types, inject shell commands, write to unrelated users' PTYs or expose terminal contents. Preserve running shell sessions. Application-specific settings that cannot be reloaded live may require new windows; document limitations.

Mango should reload directly after generating its theme configuration, rather than waiting for a Quickshell file-watcher cascade. Keep background opacity application-specific where possible; avoid making text transparent by setting whole-window opacity. Wallpaper/panel updates should stay synchronised with the selected theme.

Build and install using the existing Makefile:

```sh
make -C theme-engine install
```

Equivalent compiler invocation (from repository root):

```sh
gcc -std=c17 -O2 -Wall -Wextra -Wpedantic theme-engine/theme.c -o "$HOME/.local/bin/theme"
```

Prefer strict compiler warnings and tests of all three palettes, unknown theme/key handling, malformed templates and safe failure behaviour. Previous measurements: `theme apply` took roughly 1 ms and `mmsg dispatch reload_config` roughly 35 ms in the VM, while the old UI path had a visible ~0.5 s delay. Do not assume the C engine is the performance bottleneck.

## Desktop shell and current work

Quickshell provides wallpaper rendering and a top panel. The intended layout has three independently positioned groups:

- Left: application launcher, workspaces 1–9, active window title.
- Centre: date and time, truly centred regardless of side content.
- Right: theme selector, notifications, system controls and power menu.

Use the active palette and shared style; favour native Quickshell components and the actual Mango IPC interfaces. Theme selector should use wallpaper thumbnails and apply themes coherently. Provide a searchable app launcher using desktop entries, keyboard navigation and Escape to close. Do not add a redundant Rofi/Waybar/etc. stack unless explicitly requested or a justified trade-off is discussed.

Known status at handoff (15 December 2026; recheck on disk and in the live session):

| Item | Status / next action |
|---|---|
| Native theme engine and three profiles | Working; preserve. |
| Wallpaper, panel and border theme switching | User reports switching works properly after the last fix. |
| Live Foot recolouring | User reports theme switching works; verify existing terminals specifically if relevant. |
| QML reload | Previously failed with `BarButton is not a type` at `shell.qml[98:5]`; separate `BarButton.qml` and a full restart resolved the logged error. Avoid reintroducing it. |
| Workspace buttons | Visible but clicking 1–9 did not switch workspaces. Fix against installed Mango IPC syntax; implement active/occupied state with appropriate event subscriptions if available. |
| App launcher | UI exists; Super alone did not open it. Earlier binding was Alt+Space. Verify current launcher IPC target and keyboard bindings. A release binding was proposed, not confirmed. |
| Lock screen | Significant delay observed. `--immediate-render --no-fade-in` and disabling wallpaper blur were proposed, not verified. Diagnose safely. |
| Suspend/resume | User lost access after suspend and SSH forwarding was lost. Keep suspend disabled until the VM resume path is fixed and explicitly approved for testing. |
| Network, Bluetooth, audio, notifications | Basic UI/status/control work exists; completeness and functionality are unverified. Implement only useful controls and check backends. |
| Qt compatibility | Quickshell warned it was built against Qt 6.12.0 but running with 6.12.1. Resolve via a compatible package/rebuild when appropriate; do not blindly downgrade Qt or perform partial Arch upgrades. |
| WebP | Wallpaper initially failed because of missing decoder; installing `qt6-imageformats` resolved it. |
| SSH persistence | Runtime QEMU host forwarding restored; persistent passt configuration proposed. Verify separately. |
| Fresh installation | Bootstrap and clean-machine testing remain outstanding. |

Observed package versions included `mangowm 0.19.15`, `quickshell 0.3.2`, `foot 1.28.0`, `hyprlock 0.9.8`, `starship 1.28.0`. These are not version pins or a substitute for checking `pacman -Q` and installed help. Use the actual version's syntax; avoid blindly applying examples from unrelated versions or compositors.

## Operating and safety rules

1. Start by inspecting `pwd`, `git status --short`, relevant files, `chezmoi source-path`, installed tools and version-specific interfaces. Respect pre-existing user edits and untracked files. Do not revert them.
2. For a requested feature, trace the actual code and config ownership, make a coherent patch, compile/validate it, and inspect results. No repetitive download/SCP scripts when you can edit directly. Use the smallest appropriate change, not a rewrite by default.
3. Make changes inside the project directly. For deployment to the user's home config, verify the exact targets, preserve recoverable originals where appropriate and follow tool sandbox/approval requirements. Avoid global `chezmoi apply` when unrelated changes are pending.
4. Ask before privileged package installs or system changes, destructive actions, broad permission changes, host changes, restarting the compositor/session, rebooting, locking, suspending, or shutting down. Never test lock/suspend automatically: the user has already experienced lockouts. Do not request or store passwords, SSH keys, tokens or sudo credentials. Do not disable authentication or weaken lock-screen security.
5. When changing a running desktop, validate new files before reload where tooling permits. Keep a known-good rollback path. Do not force-kill a Wayland session lock process; it can leave the session locked. Plan recovery through the VM console/SSH before asking the user to test lock or suspend. Do not send unlock signals automatically or bypass authentication.
6. GUI commands from Zed's SSH terminal may lack `WAYLAND_DISPLAY`, compositor IPC environment, or a session bus. Do not assume an SSH shell is the graphical session. Inspect the active environment and use the appropriate existing user-session mechanism, or ask the user for a minimal visual test. Do not export guessed socket values globally. The VM previously used `WAYLAND_DISPLAY=wayland-0`, but this can change.
7. Prefer official docs, installed man pages/help, local source and actual logs. Distinguish a successful command exit from a successful GUI action. Example diagnostics: `quickshell log --tail 100 --no-color`, `pgrep -a quickshell`, `theme current`, `mmsg --help`, `chezmoi diff`. Verify the actual IPC commands and responses before using them in QML.
8. Do not commit, push, reset, clean or otherwise discard user work without permission. Review `git diff` and new files; keep secrets out of Git. Avoid changing unrelated files.
9. Finish with a concise summary: changes made, tests actually run and their results, anything still unverified or blocked, and any single necessary manual action. Never present illustrative output as a command for the user to run. Do not claim tests passed that you did not execute.

## Definition of done for desktop features

A feature is not complete just because its code compiles or configuration deploys. Check its actual functionality, resource impact where material, interaction speed, keyboard usability, appearance under all three palettes, central configuration ownership and rollback/reproducibility. Record any application-specific theming or live-reload limitations. Do not claim that the entire desktop is themed or optimised until the relevant applications and measurements have been checked. Maintain a concise inventory of theme integrations and their live-update support as the system expands.

## Suggested first assignment for Codex

Inspect the repository and reconcile the actual current state with this handoff. Then fix workspace switching and active/occupied workspace indicators, make the launcher accessible via Super alone without breaking other shortcuts, and disable the broken suspend action. Inspect the lock-screen performance and Qt mismatch, but do not lock/suspend/reboot or install packages without approval. Preserve the working theme switching, C engine, wallpapers and directory structure. Validate the changed code, deploy only the intended changes where authorised, and identify any remaining visual tests the user must perform in Mango.
