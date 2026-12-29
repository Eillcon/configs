# Settings interaction design

Use semantic controls instead of exposing raw JSON values. The editor is original and inherits the personal theme, including its stable recovery geometry.

References consulted 2026-12-29:
- KDE font chooser: https://docs.kde.org/stable_kf6/en/khelpcenter/fundamentals/fonts.html — installed families and visual type samples.
- KDE cursor theme manager: https://docs.kde.org/stable_kf6/en/plasma-workspace/kcontrol/cursortheme/ — selection from installed themes, deliberate Apply.
- GNOME HIG: https://developer.gnome.org/hig/patterns/controls/drop-downs.html and https://developer.gnome.org/hig/patterns/controls/sliders.html — choose discrete options, pair ranges with precise values, switches for two states.
- Windows fonts: https://support.microsoft.com/en-gb/windows/experience/personalization/manage-fonts-in-windows — searchable installed fonts and preview.
- macOS Appearance: https://support.apple.com/en-gb/guide/mac-help/mchl52e1c2d2/mac and https://developer.apple.com/design/human-interface-guidelines/color-wells — visual options and clickable colour samples rather than hex alone.
- Noctalia: https://docs.noctalia.dev/noctalia/configuration/appearance/ — semantic appearance groups and common visual controls.
- Quickshell icon theme: https://quickshell.org/docs/v0.3.0/guide/advanced/ — supported startup pragma; icon changes take effect on restart.
- Hyprland workspace rules: https://wiki.hypr.land/configuring/core/rules/workspace-rules/ — per-workspace persistent and layout rules.

Controls:
- Searchable installed font/cursor/icon/preset/wallpaper choices; font samples use the chosen family. Mono options use Fontconfig spacing. Font style/weight is not exposed until supported by source schema/adapters.
- Toggles for booleans; sliders with exact units for continuous quantities; steppers for small discrete counts; free text only for genuinely editable content (custom labels, dates/formats, hex).
- Colour wells open a bounded saturation/value plane with hue slider and existing theme swatches. Preview remains explicit and resolver validates contrast.
- Basic/advanced modes, cross-category search, draft review, checked/disabled states; keep source edits separate from preview. App modules with no alternatives are reported honestly.
- Desktop source settings and shortcut registry use one locked transactional deployment and source rollback on ordinary errors. Review reflects exact changed properties, not yet a full diff of generated files. No GUI auto-commit/push.

Limitations: no live display write until compositor-specific independent watchdog is verified; no arbitrary changes to the installed system or application/package installation; GUI source edits still restricted to the verified VM by the existing deployment guard. Real QML/runtime verification remains mandatory.
