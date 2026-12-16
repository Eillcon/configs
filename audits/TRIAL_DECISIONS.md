# Plugin trial — final scope clarification
Date: 2026-12-16. Supplements PLUGIN_DEPENDENCY_AUDIT.md; newer user decisions supersede older automatic session-restoration and all-feature requirements.

## Desktop
User is happy to trial Mango + Noctalia with the central attached notch and adjacent bubbles. Preserve nine workspaces, four normally visible, clock idle and no bottom dock. Exact notch morphing remains a visual trial, not a blocker requiring a custom shell.

## Launcher
Choice remains open pending capability and theme trial. Start with native Noctalia (Plugin Hub and reviewed providers as needed); trial Vicinae separately, not as a permanently running second launcher. Noctalia supports global/prefix providers, native applications, windows, calculator, emoji, panels, wallpapers, session actions, custom dmenu and Luau providers. Vicinae adds strong indexed file search, snippets/text expansion, browser tab integration (requires browser extension), clipboard and React/TypeScript extensions. Native Noctalia is automatically theme-coherent. Vicinae has TOML themes; Noctalia custom templates can generate a compatible palette, with reload and mode switching to test. Do not enable two clipboard history collectors unnecessarily. Test common actions, latency, theme accuracy, keyboard ergonomics, and incremental PSS/CPU cost. No final launcher selection yet.
Sources:
- https://docs.noctalia.dev/noctalia/v5.8.0/launcher/
- https://docs.noctalia.dev/noctalia/v5.8.0/theming/app-theming/
- https://docs.vicinae.com/
- https://docs.vicinae.com/theming/getting-started
- https://docs.vicinae.com/quickstart/mango
- https://docs.vicinae.com/browser-extension
- https://docs.vicinae.com/snippets

## Saved project workspaces, not whole-session restoration
User explicitly wants named workspace snapshots/presets for a specific project: apps, project directory, browser context and window positions/layout. Manually reopening Zed folders or browser tabs is acceptable. Do not require automatic previous-session restore, browser profile capture, process checkpointing or porting Hyprland Workspace Restore in full.
Start with explicit named save/open workflows. Store layout, tag, app roles, optional relative project directory, user-selected URLs/bookmarks or saved browser tab group reference; optionally capture current window ordering and floating geometry where Mango exposes them. Use per-machine display placement and resolve paths through local project roots. Zed CLI can open a specified directory; browser tabs may be restored manually or opened from explicitly saved URLs. Never scrape private tab history/cookies or store work/private URLs in Git by default. Existing applications remain open unless user explicitly chooses otherwise. Reopening must not kill processes or duplicate windows unnecessarily. Mango mmsg state queries and window rules are documented; validate the installed version's geometry/layout restoration before promising exact restoration. Prefer built-in placement and simple preset launch commands over a custom daemon. Named presets can be part of the initial trial; one-click capture of arbitrary current layouts is an integration gap, not a requirement to delay baseline install.
Sources:
- https://mangowm.github.io/docs/wm/ipc/
- https://mangowm.github.io/docs/wm/window-management/rules/
- https://zed.dev/docs/reference/cli

## Gaming
User wants Performance Plus only if useful and asks about overlap with GameMode. If using Feral GameMode, it owns game lifecycle and system-level scheduling/governor/I/O changes; Performance Plus owns desktop effects/widget visibility. It has explicit enable/disable IPC and uses Mango's config overlay. GameMode start/end scripts are candidates for invoking these actions in the correct Wayland session; test environment propagation, multiple concurrent games, abnormal exits and recovery. Avoid independent automatic detectors or two owners of power profile. Disable Performance Plus power-profile switching, wallpaper removal, DND/notification clearing, media pause and other unrequested defaults. Fullscreen-only panel hiding and keyboard remapping bypass require separate verification; do not hide panel globally merely because a game is open. No GPU overclocking or security mitigation changes introduced by our integration. Compare baseline, GameMode alone and GameMode plus Performance Plus before committing to plugin. Lutris/Steam retained, games accessible in palette. No overlay default.
Sources:
- https://github.com/FeralInteractive/gamemode
- https://github.com/FeralInteractive/gamemode/blob/master/example/gamemode.ini
- https://noctalia.dev/plugins/community/performance-plus

## Automation and trial
Editable rules/config and native hooks are acceptable. Do not build visual automation editor. User is happy to trial initial features with these decisions; no mandate for a complete feature checklist or custom gap-filling before first usable prototype. Start with compatible native shell and selected apps, then reviewed plugins incrementally. Preserve prior branches, personal configs and separate linux/apps/hardware modules. No runtime tests, actual dependency transaction, new implementation or install performed in this clarification.
