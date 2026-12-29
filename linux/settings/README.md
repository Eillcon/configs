# Settings interaction design

Use semantic controls instead of exposing raw JSON values. The editor is original and inherits the personal theme, including its stable recovery geometry.

References consulted 2026-12-29:
- KDE font chooser: https://docs.kde.org/stable_kf6/en/khelpcenter/fundamentals/fonts.html — installed families and visual type samples.
- KDE cursor theme manager: https://docs.kde.org/stable_kf6/en/plasma-workspace/kcontrol/cursortheme/ — selection from installed themes, deliberate Apply.
- GNOME HIG: https://developer.gnome.org/hig/patterns/controls/drop-downs.html and https://developer.gnome.org/hig/patterns/controls/sliders.html — choose discrete options, pair ranges with precise values, switches for two states.
- Windows fonts: https://support.microsoft.com/en-gb/windows/experience/personalization/manage-fonts-in-windows — searchable installed fonts and preview.
- macOS Appearance: https://support.apple.com/en-gb/guide/mac-help/mchl52e1c2d2/mac and https://developer.apple.com/design/human-interface-guidelines/color-wells — visual options and clickable colour samples rather than hex alone.
- Noctalia: https://docs.noctalia.dev/noctalia/configuration/appearance/ — semantic appearance groups and common visual controls.
- Quickshell icon theme: https://quickshell.org/docs/v0.3.0/guide/advanced/ — supported startup pragma; the personal shell now resolves its application icons dynamically instead of relying on the pragma for live changes.
- Hyprland workspace rules: https://wiki.hypr.land/configuring/core/rules/workspace-rules/ — per-workspace persistent and layout rules.

Controls:
- Searchable installed font/cursor/icon/preset/wallpaper choices; font samples use the chosen family. Mono options use Fontconfig spacing. Font style/weight is not exposed until supported by source schema/adapters.
- Toggles for booleans; sliders with exact units for continuous quantities; steppers for small discrete counts; free text only for genuinely editable content (custom labels, dates/formats, hex).
- Colour wells open a saturation/value plane, hue slider, RGB controls, hex input and existing theme swatches. Any valid RGB colour is allowed, even identical foreground and background; settings do not substitute a recovery palette or clamp opacity. Appearance edits preview automatically after a short debounce.
- Basic/advanced modes, cross-category search, draft review, checked/disabled states; keep source edits separate from preview. App modules with no alternatives are reported honestly.
- Desktop source settings and shortcut registry use one locked transactional deployment and source rollback on ordinary errors. Review reflects exact changed properties, not yet a full diff of generated files. No GUI auto-commit/push.

Limitations: no live display write until compositor-specific independent watchdog is verified; no arbitrary changes to the installed system or application/package installation; GUI source edits still restricted to the verified VM by the existing deployment guard. Real QML/runtime verification remains mandatory.

## Stage 11 corrections

Appearance drafts auto-preview in the actual shell (not a sample), supported Hyprland geometry/opacity/shadow/blur/borders and layer rules, Foot palette and wallpaper. Selected app adapter files are temporarily previewed and restored on Cancel or before Apply. Existing native app fonts, native app icons, XCursor and app-specific reload behavior remain limited; settings recovery chrome bounds only extreme geometry values. Theme switches and appearance Apply update the running shell without a restart; only changed native settings are sent, and shell code changes still require a scoped restart. Audio is an immediate PipeWire device/stream control page (no source draft); default input/output, volume and mute are live. Per-stream routing and EQ remain future work. Source changes across appearance, desktop and shortcuts are listed together on dismissal and apply via one deployment transaction. Discard restores the preview; Keep editing retains drafts. Simulated deployments cover combined rollback; actual Qt/Wayland and PipeWire behaviour requires VM acceptance.

- Workspace indicator style is a visual panel token saved in the active theme (or inherited from its preset/default); it previews with the theme and appears in both Appearance → Panel and Display & workspaces. Workspace count, names, layout, input and shortcuts are global functional settings. Existing legacy global indicator values remain inherited defaults, but the editor no longer writes them.
- Unsaved changes use a content-height, scrollable confirmation layer with theme/global labels, Apply, Discard and Keep editing. It retains the focus/dismissal guard and bounded recovery geometry.

- Appearance has named Theme and Preset selectors; preset changes edit the currently inherited shared preset, while theme overrides take precedence. Both can be in one draft and confirmation identifies its exact source. Change inheritance on the Preset tab; apply before switching to another theme. The manager selects themes by double-click or Select theme. Theme switching waits for deployment before refreshing the shell and restores the settings section, search/basic-advanced state, appearance category, edit target, component scope, manager selection and scroll.
- Settings are non-dismissing on outside clicks. Super+I, Escape while settings has focus, Alt+Q and Super+Q request dismissal; dirty drafts retain the global confirmation. The Q shortcuts fall back to normal graceful window close when settings is not open.

- In Appearance, New theme and New preset create independent profiles without copying another. The integrated profile browser shows wallpaper, swatches and font, with the selected theme or preset settings underneath. Single-click browses/edits, double-click or Use theme activates. The named Editing Theme/Preset toggle stays visible; the Inheritance tab assigns a preset rather than editing it. Select a theme to follow its inherited preset unless preset drafts are already pinned. Per-field hints identify inactive and overridden settings, native limitations, and scopes without a consumer. Wallpaper and preset choices are normal drafts; Apply saves directly, queues automatically behind any active preview, and keeps the same settings page. Closing dirty settings still requests confirmation. Inactive themes and unused presets can be edited without activating them. A session wallpaper override is preserved.

- Settings expand downward from the Dynamic Island on the opening monitor, with a taller surface (92% of available display height) and the side capsules moving aside. The global footer stays visible across categories; Apply and Clear changes use the active accent when dirty. Clear changes discards all staged source edits without closing. Left/right keys and arrow buttons browse the selected profile type without activating a theme; text fields retain their normal arrow-key editing. The standalone theme picker also has arrow buttons.
