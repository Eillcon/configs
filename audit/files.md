# Complete pinned source register

Every tracked blob is listed below. All Git hash comparisons passed. For text, references cover the full file; contiguous or repetitive lines are grouped by behavior. A linked issue is the detailed line-specific defect record; general validation gaps are not assertions of runtime failure. Zero-byte placeholders have no lines to inspect. The three binary assets were decoded and hash checked, not visually compared on a live desktop. This register excludes generated untracked Python caches.

| Path | Lines | Review / observation |
|---|---:|---|
| `.chezmoiroot` | 1 | 1: selects chezmoi subdirectory; include paths rely on that source root. |
| `.gitignore` | 2 | 1–2: generated appearance and Python cache ignored; does not protect personal secrets by itself (A29). |
| `README.md` | 288 | 1–43: architecture, install entry points and scope; 44–288: original staged requirements and historical completion claims, assessed individually in requirements.md; A05/A29/A34. |
| `apps/brave/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'brave', 'terminal': False}, 'packages': {'arch': {'native': [], 'aur': ['brave-bin']}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/foot/foot.ini` | 4 | 1–4: includes generated theme, font selection; app schema not tested (A37). |
| `apps/foot/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'foot', 'terminal': False}, 'packages': {'arch': {'native': ['foot'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/foot/theme.ini.template` | 23 | 1–23: ANSI and semantic color mapping; not validated by Foot (A17/A37). |
| `apps/gamemode/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'gamemoderun', 'terminal': False}, 'packages': {'arch': {'native': ['gamemode', 'lib32-gamemode'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/lutris/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'lutris', 'terminal': False}, 'packages': {'arch': {'native': ['lutris'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/mise/config.toml` | 2 | 1–2: empty tools table; no selected runtimes actually installed (A05). |
| `apps/mise/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'mise', 'terminal': True}, 'packages': {'arch': {'native': ['mise'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/starship/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'starship', 'terminal': False}, 'packages': {'arch': {'native': ['starship'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/starship/starship.toml` | 87 | 1–8: upstream attribution and palette; 9–87: prompt sections, git context and time; no interactive benchmark or upstream licence verification (A28). |
| `apps/steam/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'steam', 'terminal': False}, 'packages': {'arch': {'native': ['steam'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/yazi/keymap.toml` | 2 | 1–2: custom bindings config; application schema unverified. |
| `apps/yazi/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'yazi', 'terminal': True}, 'packages': {'arch': {'native': ['yazi', 'fd', 'ripgrep', 'fzf', 'ffmpeg', 'imagemagick', '7zip', 'poppler'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/yazi/theme.toml.template` | 18 | 1–18: semantic color token adapter; application schema and accessibility unverified (A37). |
| `apps/yazi/yazi.toml` | 5 | 1–5: app-level settings; schema unverified. |
| `apps/zed/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'zed', 'terminal': False}, 'packages': {'arch': {'native': ['zed'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/zed/theme.json.template` | 43 | 1–43: JSON palette adapter; not automatic theme activation or application schema acceptance (A26/A37). |
| `apps/zsh/aliases.zsh` | 27 | 1–27: package shortcuts and directory/file workflow; partial-upgrade hazard after manual database refresh; no actual interactive alias execution test (A25). |
| `apps/zsh/module.toml` | 8 | 1–8: module metadata, command, terminal flag, package and role fields reviewed: {'application': {'command': 'zsh', 'terminal': True}, 'packages': {'arch': {'native': ['zsh', 'zoxide', 'fzf'], 'aur': []}}}; resolver uses these but does not automatically deploy new modules (A02/A10/A34). |
| `apps/zsh/zshrc` | 38 | 1–8: history; 9–22: integrations and selected shell environment; 24–32: yazi cwd workflow; remaining lines local overrides; cleanup and desktop activation gaps (A25). |
| `check.sh` | 5 | 1–5: fail-fast shell and unittest invocation; passed with skips, not clean runtime deployment. |
| `chezmoi/.chezmoiignore` | 47 | 1–47: selected/empty file guards examined against all deployed templates; manual ownership list; empty monitors break mandatory require (A03/A10/A36). |
| `chezmoi/README.md` | 16 | 1–16: source ownership and dry-run/application instructions; target inventory stale (A29). |
| `chezmoi/dot_config/foot/foot.ini.tmpl` | 1 | 1–1: render generated app theme adapter; app schema and selected-app ownership issues (A10/A37). |
| `chezmoi/dot_config/hypr/animations.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/animations.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/appearance.lua.tmpl` | 9 | 1–9: shared style/color Lua mapping; runtime compositor validation absent (A16/A37). |
| `chezmoi/dot_config/hypr/autostart.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/autostart.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/env.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/env.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/hyprland.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/hyprland.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/input.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/input.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/keybinds.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/keybinds.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/layerrules.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/layerrules.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/layouts.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/layouts.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/look.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/look.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/monitors.lua.tmpl` | 1 | 1–1: dynamic selected monitor include; empty shared fallback risk (A03). |
| `chezmoi/dot_config/hypr/programs.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/programs.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/selected_apps.lua.tmpl` | 5 | 1–5: render role/command/terminal data as Lua; permissive role validation (A02). |
| `chezmoi/dot_config/hypr/shortcuts.lua.tmpl` | 9 | 1–9: generated native shortcut table; missing required ID validation (A01). |
| `chezmoi/dot_config/hypr/windowrules.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/windowrules.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/workspaces.lua.tmpl` | 1 | 1–1: source include of `linux/hyprland/workspaces.lua`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/hypr/xdph.conf.tmpl` | 1 | 1–1: source include of `linux/hyprland/xdph.conf`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/mise/config.toml.tmpl` | 1 | 1–1: source include of `apps/mise/config.toml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/personal-desktop/appearance/active.json.tmpl` | 1 | 1–1: generated JSON from deployment data; render/consumer integration unverified. |
| `chezmoi/dot_config/personal-desktop/shortcuts.json.tmpl` | 1 | 1–1: source include of `linux/shortcuts.json`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Button.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Button.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Card.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Card.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/CoverArt.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/CoverArt.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/DesktopText.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/DesktopText.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Divider.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Divider.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Graph.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Graph.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Heading.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Heading.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Icon.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Icon.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/IconButton.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/IconButton.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Input.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Input.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/LayerSurface.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/LayerSurface.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/ListRow.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/ListRow.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/NotchShape.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/NotchShape.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Pill.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Pill.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Popup.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Popup.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Preview.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Preview.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Progress.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Progress.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Ring.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Ring.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/ScrollArea.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/ScrollArea.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/SettingGroup.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/SettingGroup.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/SettingRow.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/SettingRow.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Slider.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Slider.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Spectrum.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Spectrum.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Surface.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Surface.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Tabs.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Tabs.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/components/Toggle.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/components/Toggle.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/core/Commands.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/Commands.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/core/Icons.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/Icons.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/core/Motion.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/Motion.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/core/Settings.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/Settings.qml`; target exists, nonempty; actual Chezmoi render skipped. Nested template rendering required (A30). |
| `chezmoi/dot_config/quickshell/personal/core/Style.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/Style.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/core/Theme.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/Theme.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/core/qmldir.tmpl` | 1 | 1–1: source include of `linux/quickshell/core/qmldir`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/quickshell/personal/shell.qml.tmpl` | 1 | 1–1: source include of `linux/quickshell/shell.qml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/starship.toml.tmpl` | 1 | 1–1: source include of `apps/starship/starship.toml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/yazi/keymap.toml.tmpl` | 1 | 1–1: source include of `apps/yazi/keymap.toml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/yazi/theme.toml.tmpl` | 1 | 1–1: render generated app theme adapter; app schema and selected-app ownership issues (A10/A37). |
| `chezmoi/dot_config/yazi/yazi.toml.tmpl` | 1 | 1–1: source include of `apps/yazi/yazi.toml`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_config/zed/themes/personal-desktop.json.tmpl` | 1 | 1–1: render generated app theme adapter; app schema and selected-app ownership issues (A10/A37). |
| `chezmoi/dot_config/zsh/aliases.zsh.tmpl` | 1 | 1–1: source include of `apps/zsh/aliases.zsh`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_local/bin/executable_personal-wallpaper.tmpl` | 1 | 1–1: source include of `linux/appearance/wallpaper.sh`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_local/share/wallpapers/f40.webp.tmpl` | 1 | 1–1: source include of `linux/appearance/wallpapers/f40.webp`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_local/share/wallpapers/iss.webp.tmpl` | 1 | 1–1: source include of `linux/appearance/wallpapers/iss.webp`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_local/share/wallpapers/pantheon.webp.tmpl` | 1 | 1–1: source include of `linux/appearance/wallpapers/pantheon.webp`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `chezmoi/dot_zshrc.tmpl` | 7 | 1–7: source include of `apps/zsh/zshrc`; target exists, nonempty; actual Chezmoi render skipped. Static source reviewed separately. |
| `defaults.toml` | 10 | 1–10: selection/roles centralised; resolver membership not role capability (A02/A34). |
| `hardware/desktop/packages.txt` | 7 | 1–7: profile-specific packages; profile isn't a complete hardware declaration (A34). |
| `hardware/desktop/profile.toml` | 8 | 1–8: profile identity and selection overrides; driver probing still dynamic. |
| `hardware/laptop/packages.txt` | 7 | 1–7: profile packages; hybrid/other GPU support not verified (A35). |
| `hardware/laptop/profile.toml` | 8 | 1–8: profile identity and app overrides; actual laptop conditions untested (A35). |
| `hardware/vm/monitors.lua` | 3 | 1–3: 1920x1080 QEMU descriptor override; VirtualBox match unverified (A21). |
| `hardware/vm/packages.txt` | 4 | 1–4: virtual profile packages; no hypervisor guard (A06). |
| `hardware/vm/profile.toml` | 6 | 1–6: overrides and VM graphics selection; bypasses physical GPU checks (A06). |
| `install.sh` | 4 | 1–4: thin executable Python wrapper; interpreter prerequisite not bootstrapped (A05). |
| `linux/appearance/README.md` | 12 | 1–12: palette source and generator contract; provenance/rights unverified (A28). |
| `linux/appearance/apply.py` | 26 | 1–26: argument forwarding and apply entry; inherits sync error/rollback limits (A04). |
| `linux/appearance/generate.py` | 171 | 1–57: paths/semantic color definitions; 58–77: validation/ranges; 80–110: contrast/extraction; 113–132: theme generation; 135–156: adapters; 157–171: entry/serialization; A10/A16/A17/A37. |
| `linux/appearance/style.json` | 21 | 1–21: geometry, motion, typography, theme/icon tokens; not every token applied to native apps (A16/A26). |
| `linux/appearance/themes/f40.json` | 18 | 1–18: named wallpaper and fixed semantic palette; all 13 palette values match original saved source; contrast subset verified, asset rights not established (A17/A28). |
| `linux/appearance/themes/iss.json` | 18 | 1–18: named wallpaper and fixed semantic palette; all 13 palette values match original saved source; contrast subset verified, asset rights not established (A17/A28). |
| `linux/appearance/themes/pantheon.json` | 18 | 1–18: named wallpaper and fixed semantic palette; all 13 palette values match original saved source; contrast subset verified, asset rights not established (A17/A28). |
| `linux/appearance/wallpapers/f40.webp` | binary | Binary: hash matches pinned and original saved baseline; ImageMagick decodes. No pixel-level comparison or rights evidence (A28). |
| `linux/appearance/wallpapers/iss.webp` | binary | Binary: hash matches pinned and original saved baseline; ImageMagick decodes. No pixel-level comparison or rights evidence (A28). |
| `linux/appearance/wallpapers/pantheon.webp` | binary | Binary: hash matches pinned and original saved baseline; ImageMagick decodes. No pixel-level comparison or rights evidence (A28). |
| `linux/hyprland/animations.lua` | 12 | 1–12: configured animation curves/settings; compiled Lua only, actual compositor API not executed. |
| `linux/hyprland/autostart.lua` | 5 | 1–5: session startup commands; shell only starts once at startup, no health check (A09). |
| `linux/hyprland/env.lua` | 5 | 1–5: desktop and toolkit environment; Qt theming incomplete (A26). |
| `linux/hyprland/hyprland.lua` | 4 | 1–4: entry requires modules; missing monitors failure (A03). |
| `linux/hyprland/input.lua` | 9 | 1–9: input preferences; real mouse/keyboard not exercised. |
| `linux/hyprland/keybinds.lua` | 202 | 1–24: registry and helpers; 25–43: direction; 44–55: dispatch helpers; 56–69: geometry; 71–98: layout; 100–117: workspace state; 118–142: binding setup; 143–185: window/workspace actions; 188–202: devices/media; A01/A19/A20/A33. |
| `linux/hyprland/layerrules.lua` | 4 | 1–4: layer blur/opacity rules; namespace matching and GPU effects unverified. |
| `linux/hyprland/layouts.lua` | 1 | 1: layout configuration; actual native compositor validation unavailable. |
| `linux/hyprland/look.lua` | 17 | 1–17: common colors, gaps, border, transparency/blur; no pixel/idle verification. |
| `linux/hyprland/monitors.lua` | 1 | 1: shared automatic monitor fallback, scale 1 (A03/A21). |
| `linux/hyprland/programs.lua` | 10 | 1–10: selected application dispatch, terminal contract incomplete (A02). |
| `linux/hyprland/windowrules.lua` | 5 | 1–5: native rules; real app matching not tested. |
| `linux/hyprland/workspaces.lua` | 6 | 1–6: native workspace declarations; nine-workspace behavior not session-tested. |
| `linux/hyprland/xdph.conf` | 1 | 1: portal behavior config; screen sharing/portal selection not tested. |
| `linux/packages.txt` | 82 | 1–7: package format; 9–25: desktop/Qt; 27–46: services; 48–70: tools and future features; 72–82: fonts/icons and omissions; full package list in dependencies.md (A11/A12). |
| `linux/quickshell/components/Button.qml` | 21 | 1–21: shared controls/appearance; focus, disabled and keyboard behavior untested (A24). |
| `linux/quickshell/components/Card.qml` | 2 | 1–2: thin Surface alias; runtime import/style unverified. |
| `linux/quickshell/components/CoverArt.qml` | 2 | 1–2: image item; failure/loading/aspect behavior untested. |
| `linux/quickshell/components/DesktopText.qml` | 11 | 1–11: typography; real font metrics untested. |
| `linux/quickshell/components/Divider.qml` | 3 | 1–3: static separator; layout and contrast untested. |
| `linux/quickshell/components/Graph.qml` | 26 | 1–8: data/geometry; 9–26: Canvas drawing and invalidation; resize and nonfinite handling (A23). |
| `linux/quickshell/components/Heading.qml` | 2 | 1–2: typography wrapper; real layout untested. |
| `linux/quickshell/components/Icon.qml` | 2 | 1–2: glyph wrapper; font coverage (A31). |
| `linux/quickshell/components/IconButton.qml` | 3 | 1–3: button wrapper; accessible naming/focus untested (A24). |
| `linux/quickshell/components/Input.qml` | 15 | 1–15: text entry and style; keyboard, IME and disabled behavior untested. |
| `linux/quickshell/components/LayerSurface.qml` | 10 | 1–10: compositor layer wrapper; screen/anchor focus untested (A22). |
| `linux/quickshell/components/ListRow.qml` | 2 | 1–2: small row wrapper; interaction and layout untested. |
| `linux/quickshell/components/NotchShape.qml` | 28 | 1–8: geometry; 9–28: painted path and repaint; resize handling (A23). |
| `linux/quickshell/components/Pill.qml` | 1 | 1: thin shared surface wrapper; clipping/geometry not runtime-tested. |
| `linux/quickshell/components/Popup.qml` | 10 | 1–10: shared popup surface; focus and screen constraints untested (A22). |
| `linux/quickshell/components/Preview.qml` | 78 | 1–15: layer/size; 16–48: visual samples; 50–78: remaining controls and examples; screen fit, lifecycle and input not exercised (A08/A22). |
| `linux/quickshell/components/Progress.qml` | 17 | 1–17: progress styling/range; invalid input and resize not runtime-tested. |
| `linux/quickshell/components/Ring.qml` | 26 | 1–9: geometry/value; 10–26: canvas arc and repaint; resize/nonfinite tests absent (A23). |
| `linux/quickshell/components/ScrollArea.qml` | 10 | 1–10: scroll wrapper; pointer, touch and sizing untested. |
| `linux/quickshell/components/SettingGroup.qml` | 7 | 1–7: grouped content layout; variable length/overflow untested. |
| `linux/quickshell/components/SettingRow.qml` | 8 | 1–8: label/content layout; narrow width behavior untested. |
| `linux/quickshell/components/Slider.qml` | 24 | 1–24: slider visuals/value; RTL and accessibility tests absent (A24). |
| `linux/quickshell/components/Spectrum.qml` | 20 | 1–8: values; 9–20: Canvas spectrum drawing; resize/mutation tests absent (A23). |
| `linux/quickshell/components/Surface.qml` | 10 | 1–10: shared surface tokens; real translucency/blur not established. |
| `linux/quickshell/components/Tabs.qml` | 19 | 1–19: selected tab state and buttons; keyboard/accessibility selection untested (A24). |
| `linux/quickshell/components/Toggle.qml` | 30 | 1–30: switch visuals/state; accessibility and disabled/focus unsupported by evidence (A24). |
| `linux/quickshell/core/Commands.qml` | 18 | 1–18: selected app command construction; role/terminal contract gap (A02). |
| `linux/quickshell/core/Icons.qml` | 10 | 1–10: glyph map; no installed theme lookup or coverage validation (A31). |
| `linux/quickshell/core/Motion.qml` | 7 | 1–7: duration settings; actual animation behavior not tested. |
| `linux/quickshell/core/Settings.qml` | 10 | 1–10: generated appearance singleton; raw source is template; live refresh unverified (A30). |
| `linux/quickshell/core/Style.qml` | 13 | 1–13: typography and geometry tokens; range validation too broad (A16/A30). |
| `linux/quickshell/core/Theme.qml` | 14 | 1–14: semantic color singleton; dynamic switching not tested (A30). |
| `linux/quickshell/core/qmldir` | 6 | 1–6: singleton declarations; actual QML import resolution not tested. |
| `linux/quickshell/shell.qml` | 34 | 1–7: imports; 8–20: IPC preview entry; 21–34: lazy preview lifecycle, no live test (A08/A09/A22). |
| `linux/shortcuts.json` | 502 | 1–502: native and reserved shell/context actions; parsed by resolver and mocked native IDs, missing action/key validation; no shell activation intended (A01/A33). |
| `sync.sh` | 4 | 1–4: thin deployment wrapper; no recovery (A04). |
| `tests/hyprland_bindings.lua` | 95 | 1–95: injected Hyprland mock and dispatcher assertions; native API and physical input not exercised. |
| `tests/test_appearance.py` | 128 | 1–128: palette values, extraction, generated adapters and deployment checks; contrast subset and skipped integration (A17). |
| `tests/test_deploy.py` | 108 | 1–108: temp-home fixtures, selected/inactive config and persistence; dependency skips, no real session/transaction fault tests (A04/A27). |
| `tests/test_hyprland.py` | 130 | 1–130: Lua compiler/mock and generated deployment assertions; empty fallback test encodes bug (A03/A27). |
| `tests/test_install.py` | 197 | 1–197: mocked package/driver/multilib policy; no real pacman or GPU/runtime tests (A06/A07/A12). |
| `tests/test_quickshell.py` | 40 | 1–40: deployed files, strings, generated JSON; no QML runtime or complete placeholder allowlist (A08/A36). |
| `tests/test_resolve.py` | 93 | 1–93: profile, defaults and validation fixtures; real selected defaults not comprehensively exercised (A27). |
| `tests/test_terminal.py` | 48 | 1–48: selected app command/terminal fixtures; no real GTK launch/terminal run (A02/A25/A27). |
| `tools/deploy.py` | 111 | 1–20: paths and state; 23–34: atomic state write; 35–71: option parsing and plan; 72–90: render/apply; 92–103: verified output and reload; 104–111: entry; A04/A09/A15/A30/A32. |
| `tools/install.py` | 291 | 1–63: prerequisites and command/package inspection; 64–91: prebuilt NVIDIA/kernel checks; 92–127: GPU policy; 128–155: multilib configuration; 156–179: package verification; 180–197: AUR route; 198–233: execution options/dry run; 234–243: initial checks; 244–291: install/verify/deploy path; A05–A07/A12–A14/A35. |
| `tools/resolve.py` | 115 | 1–53: TOML and manifests; 54–77: selection/role validation; 78–86: deduped packages; 87–93: monitor fallback; 94–115: CLI plan output; A02/A03/A10/A34. |
| `tools/shortcuts.py` | 46 | 1–22: registry helpers; 23–46: validation, duplicate native chord checks; missing required IDs and keysym validation (A01/A33). |
| `linux/appearance/wallpaper.sh` | 16 | 1–8: input/setup; 9–16: daemon detection, readiness wait and wallpaper command; concurrency/diagnostic gaps (A18). |

## Empty tracked files — no implemented lines

Each is a zero-byte blob. These are not implementations; some indicate explicitly deferred features. Empty templates/source files should not be deployed (A03/A10/A36).

- `LICENSE`
- `NOTICE`
- `apps/brave/flags.conf`
- `apps/gamemode/gamemode.ini`
- `apps/zed/keymap.json`
- `apps/zed/settings.json`
- `hardware/desktop/monitors.lua`
- `hardware/laptop/monitors.lua`
- `linux/environment.conf`
- `linux/quickshell/Commands.qml`
- `linux/quickshell/capture/CaptureBar.qml`
- `linux/quickshell/capture/CaptureOverlay.qml`
- `linux/quickshell/controls/Audio.qml`
- `linux/quickshell/controls/Bluetooth.qml`
- `linux/quickshell/controls/Brightness.qml`
- `linux/quickshell/controls/ControlCentre.qml`
- `linux/quickshell/controls/Media.qml`
- `linux/quickshell/controls/Mixer.qml`
- `linux/quickshell/controls/Network.qml`
- `linux/quickshell/controls/Notifications.qml`
- `linux/quickshell/controls/Power.qml`
- `linux/quickshell/controls/Toggles.qml`
- `linux/quickshell/core/settings.json`
- `linux/quickshell/data/agents.json`
- `linux/quickshell/data/commands.json`
- `linux/quickshell/data/projects.json`
- `linux/quickshell/data/snippets.json`
- `linux/quickshell/data/symbols.json`
- `linux/quickshell/island/ActivityRow.qml`
- `linux/quickshell/island/Clock.qml`
- `linux/quickshell/island/Island.qml`
- `linux/quickshell/island/IslandState.qml`
- `linux/quickshell/island/Media.qml`
- `linux/quickshell/island/MediaPanel.qml`
- `linux/quickshell/island/Notification.qml`
- `linux/quickshell/island/Osd.qml`
- `linux/quickshell/island/Privacy.qml`
- `linux/quickshell/island/Recording.qml`
- `linux/quickshell/island/System.qml`
- `linux/quickshell/island/Timer.qml`
- `linux/quickshell/island/Workspace.qml`
- `linux/quickshell/launcher/Actions.qml`
- `linux/quickshell/launcher/History.qml`
- `linux/quickshell/launcher/Launcher.qml`
- `linux/quickshell/launcher/Preview.qml`
- `linux/quickshell/launcher/Registry.qml`
- `linux/quickshell/launcher/Result.qml`
- `linux/quickshell/launcher/Search.qml`
- `linux/quickshell/launcher/providers/Agents.qml`
- `linux/quickshell/launcher/providers/Applications.qml`
- `linux/quickshell/launcher/providers/Browser.qml`
- `linux/quickshell/launcher/providers/Calculator.qml`
- `linux/quickshell/launcher/providers/Clipboard.qml`
- `linux/quickshell/launcher/providers/Commands.qml`
- `linux/quickshell/launcher/providers/FileContents.qml`
- `linux/quickshell/launcher/providers/Files.qml`
- `linux/quickshell/launcher/providers/Games.qml`
- `linux/quickshell/launcher/providers/Projects.qml`
- `linux/quickshell/launcher/providers/Settings.qml`
- `linux/quickshell/launcher/providers/Shortcuts.qml`
- `linux/quickshell/launcher/providers/Snippets.qml`
- `linux/quickshell/launcher/providers/Symbols.qml`
- `linux/quickshell/launcher/providers/System.qml`
- `linux/quickshell/launcher/providers/Themes.qml`
- `linux/quickshell/launcher/providers/Windows.qml`
- `linux/quickshell/launcher/providers/Workspaces.qml`
- `linux/quickshell/lock/Authentication.qml`
- `linux/quickshell/lock/Clock.qml`
- `linux/quickshell/lock/LockScreen.qml`
- `linux/quickshell/lock/LockSurface.qml`
- `linux/quickshell/lock/Media.qml`
- `linux/quickshell/lock/Power.qml`
- `linux/quickshell/notifications/History.qml`
- `linux/quickshell/notifications/NotificationCard.qml`
- `linux/quickshell/notifications/Popup.qml`
- `linux/quickshell/overview/Overview.qml`
- `linux/quickshell/overview/Window.qml`
- `linux/quickshell/overview/WindowSwitcher.qml`
- `linux/quickshell/overview/Workspace.qml`
- `linux/quickshell/panel/Battery.qml`
- `linux/quickshell/panel/Bluetooth.qml`
- `linux/quickshell/panel/Network.qml`
- `linux/quickshell/panel/Notifications.qml`
- `linux/quickshell/panel/Panel.qml`
- `linux/quickshell/panel/Reserve.qml`
- `linux/quickshell/panel/Tray.qml`
- `linux/quickshell/panel/Volume.qml`
- `linux/quickshell/panel/Workspaces.qml`
- `linux/quickshell/panel/Zone.qml`
- `linux/quickshell/qmldir`
- `linux/quickshell/scripts/agents.py`
- `linux/quickshell/scripts/applications.py`
- `linux/quickshell/scripts/browser.py`
- `linux/quickshell/scripts/calculator.py`
- `linux/quickshell/scripts/capture.py`
- `linux/quickshell/scripts/cava.conf`
- `linux/quickshell/scripts/clipboard.py`
- `linux/quickshell/scripts/games.py`
- `linux/quickshell/scripts/lyrics.py`
- `linux/quickshell/scripts/monitors.py`
- `linux/quickshell/scripts/network.py`
- `linux/quickshell/scripts/privacy.py`
- `linux/quickshell/scripts/record.py`
- `linux/quickshell/scripts/stats.py`
- `linux/quickshell/services/Agents.qml`
- `linux/quickshell/services/Applications.qml`
- `linux/quickshell/services/Audio.qml`
- `linux/quickshell/services/Battery.qml`
- `linux/quickshell/services/Bluetooth.qml`
- `linux/quickshell/services/Brightness.qml`
- `linux/quickshell/services/Capture.qml`
- `linux/quickshell/services/Clipboard.qml`
- `linux/quickshell/services/Compositor.qml`
- `linux/quickshell/services/Idle.qml`
- `linux/quickshell/services/Lock.qml`
- `linux/quickshell/services/Lyrics.qml`
- `linux/quickshell/services/Media.qml`
- `linux/quickshell/services/Monitors.qml`
- `linux/quickshell/services/Network.qml`
- `linux/quickshell/services/Notifications.qml`
- `linux/quickshell/services/Polkit.qml`
- `linux/quickshell/services/Power.qml`
- `linux/quickshell/services/Privacy.qml`
- `linux/quickshell/services/Recorder.qml`
- `linux/quickshell/services/Session.qml`
- `linux/quickshell/services/Shortcuts.qml`
- `linux/quickshell/services/Spectrum.qml`
- `linux/quickshell/services/Stats.qml`
- `linux/quickshell/services/Timer.qml`
- `linux/quickshell/services/Tray.qml`
- `linux/quickshell/services/Wallpaper.qml`
- `linux/quickshell/session/SessionMenu.qml`
- `linux/quickshell/settings/Appearance.qml`
- `linux/quickshell/settings/Applications.qml`
- `linux/quickshell/settings/Audio.qml`
- `linux/quickshell/settings/Bluetooth.qml`
- `linux/quickshell/settings/Controls.qml`
- `linux/quickshell/settings/Displays.qml`
- `linux/quickshell/settings/Input.qml`
- `linux/quickshell/settings/Island.qml`
- `linux/quickshell/settings/Network.qml`
- `linux/quickshell/settings/Notifications.qml`
- `linux/quickshell/settings/Panel.qml`
- `linux/quickshell/settings/Power.qml`
- `linux/quickshell/settings/Search.qml`
- `linux/quickshell/settings/SettingsWindow.qml`
- `linux/quickshell/settings/Shortcuts.qml`
- `linux/quickshell/settings/Sidebar.qml`
- `linux/quickshell/settings/Wallpaper.qml`
- `linux/quickshell/settings/Windows.qml`
- `linux/sddm/Main.qml`
- `linux/sddm/components/Account.qml`
- `linux/sddm/components/Avatar.qml`
- `linux/sddm/components/Capsule.qml`
- `linux/sddm/components/Clock.qml`
- `linux/sddm/components/PowerRow.qml`
- `linux/sddm/components/RingSpinner.qml`
- `linux/sddm/components/SessionPicker.qml`
- `linux/sddm/components/Theme.qml`
- `linux/sddm/display-setup.sh`
- `linux/sddm/metadata.desktop`
- `linux/sddm/sddm.conf`
- `linux/services.sh`
