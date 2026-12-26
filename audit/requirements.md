# Original stage plan and traceability

Source: [pinned README](https://github.com/Eillcon/old_configs/blob/ee8b9f35564eeae23382913fedd5ae265db2cc58/README.md). No later branch assumptions. Original stages are documented in this README; no separate stage-plan text file is present in the pinned tree. The scope is a bootable x86_64 Arch/CachyOS system, not a distro installer. The new project extends this scope, and is intentionally not implemented by this audit.

| Requirement | Evidence in old snapshot | Assessment |
|---|---|---|
| S1: one defaults file and active role apps | README 5–25,44–47; defaults.toml; tools/resolve.py:49–93 | Actual baseline plans resolved for all 3 profiles; role validation incomplete (A02); app packages split across modules, not fully central in Linux. |
| S1: per-device add/exclude/override | hardware/{desktop,laptop,vm}/profile.toml; resolve.py:57–61,75–85 | VM excludes gaming, role apps always included; tests passed; laptop GPU unknown; A06/A35. |
| S1: native/AUR separate and dedup | resolve.py:39–47,69–86, check.sh:4 | Verified actual resolved plan; no availability/provider check. |
| S1: monitor override/fallback | resolve.py:87–93; hardware/vm/monitors.lua:1–3 | Default fallback logic exists but empty fallback fails compositor (A03), VirtualBox applicability untested. |
| S2: explicit preview/apply/verify | README 48–88; sync.sh; deploy.py:37–107 | Chezmoi commands wired, no live integration test here. Default preview uses diff. |
| S2: persistent profile and appearance | deploy.py:47–63,68–90 | Saved local data outside Git; nontransactional on failures. |
| S2: only active apps, no empty placeholders | chezmoi/.chezmoiignore:2–47; templates | Hard-coded supported selections; does not generalize to arbitrary modules; monitor exception bug; old app configs left untouched, not removed. |
| S3: native full upgrade, AUR review | README 89–152; install.py:182–197,220–291 | Mock tests pass, no actual Arch transaction. Package existence and final module compatibility not proven. |
| S3: multilib opt-in | install.py:131–155,249–271 | Explicit opt-in and numbered backup; actual privileged path untested. |
| S3: GPU policy | install.py:41–128,164–179; hardware/*/packages.txt | VM Mesa/software Vulkan, Intel/AMD and limited RTX 4060 Ti; mocked branch coverage, no actual acceleration, kernel boot or multimonitor tests. |
| S4: terminal workflow | README 153–156; apps/zsh/*, foot/*, starship/*, yazi/*, mise/*; dot_zshrc.tmpl | TOML and Zsh syntax pass; actual app config/interaction tests needed. Mise tools empty, login shell manual and Yazi custom clipboard deferred by plan. |
| S5: native Hyprland configuration | README 157–204; linux/hyprland/*.lua | All Lua compiles against Lua 5.4; mock dispatcher test passes, actual Hyprland 0.57.2 API not validated. |
| S5: GB keyboard, 10 workspaces, layouts and shortcuts | input.lua, workspaces.lua, shortcuts.json, keybinds.lua | Registry and mocked dispatch are partially tested; exact behavior/keyboard release/focus states live untested. Preserve original 10 at this reference; later preferences not assumed. |
| S5: inactive future shortcut actions | shortcuts.json:4–166; keybinds.lua | Reserved shell actions not wired, intended. Native key list includes original Super+S capture, Super+R record, Super+X session reservations, not later guesses. |
| S6: central appearance | README 205–264; style.json, themes/*.json, generate.py | Fixed/generated palette tests pass; no complete app/Wayland render evidence. Geometry: padding 10, radius 2, border 1, gaps 1/2, 80% shell/terminal alpha, 100% windows, blur size 6/pass 2, shadows false, 150 ms. |
| S6: original assets, theme retention and derived colors | appearance README; generate.py, deploy.py, wallpaper.sh, wallpaper templates | 3 exact original asset hashes; source palettes match 13 values each; generation passes. Real wall rendering and persistence blocked by Chezmoi availability. |
| S6: theme adapters and compositor | generate.py:135–156; apps/{foot,yazi,zed}/*.template; look/env/animations.lua | Config files and parse tests, not actual app acceptance. GTK/Qt, login/lock deferred by original plan. |
| S7: shared core/component library | README 265–288; 25 components, six core singletons and qmldir | Static implementation; deployed templates exist. Not QML runtime-verified. |
| S7: launcher only on demand (component preview, not app launcher) | shell.qml:8–34; Preview.qml | LazyLoader inactive and IPC declarations; test verifies string and files, no actual runtime. |
| S7: autostart, no widgets | autostart.lua:2–5; shell.qml; template inventory | Autostart declared. No deployed panel/island/services/lock/settings. Exact allowlist and process lifecycle still need test. |
| S7: preview filter, tabs, slider and close | Preview.qml:16–76; shell.qml:16,29–30 | Demo-only values. Must exercise IPC and UI on Arch Wayland. |

## Original stage 7 is not stage 8

The panel, island, launcher, control center, notifications, overview, capture, lock and login surfaces are later work. 163 empty blobs include future placeholders as well as intentional empty overrides/license files; no implementation credit. No notch overlay exists: NotchShape is a demo canvas inside the on-demand preview. No active desktop widgets.

## Rework-specific requirements (not historical missing features mislabeled as defects)

New configs root has linux/, apps/, hardware/. Linux owns installer, packages and selections (including kernel, shell and compositor); independent reusable apps live in apps/; hardware configs in hardware/. Primary target plain Arch. Preserve bootable fallback; do not assume exact GPU on laptop. Chezmoi and Mise must be functional, not just installed. Kernel installation policy, service activation, selected runtime install and clean install gate are required for rework, not included in original stage 7. Preserve verified behavior and original assets subject to rights. Do not assume Stage 8 design. No repo implementation changes made.
