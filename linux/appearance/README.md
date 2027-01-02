# Personal appearance source

The three bundled wallpapers and named palettes were restored from the owner's
saved configuration in experimental/plugin-approach
(acd2ac735e31db34f9303690c33cab353586798c).

The wallpaper bytes came from snapshot/home/.local/share/wallpapers and
the 13 semantic colour tokens per theme from the owner's saved custom entries
in snapshot/home/.config/quickshell/theme/Palettes.qml.
No Impasto QML, widgets, branding, or palette catalogue is imported by this stage.
The original wallpaper authors/licensing are not recorded in the snapshot;
the images are retained for personal configuration reproduction.

## Stage 6 rework

These original images are copied byte-for-byte from the owner's audited
old_configs commit ee8b9f35564eeae23382913fedd5ae265db2cc58. Their authors and
licenses still need recording before further redistribution; no new rights or
license are asserted. No external images were fetched.

Theme profiles live in themes/<id>.json; the fixed baseline remains F40.
A theme can override shared style tokens, select a default wallpaper, and
override visual tokens or name a variant for individual components. The
optional component entries are visual-only, not QML/scripts/commands:

```json
{
  "name": "Example pixel theme",
  "wallpaper": "f40",
  "style": { "radius": 0, "windowRadius": 0, "blurEnabled": false, "animationMs": 0 },
  "components": {
    "dock": { "variant": "pixel", "style": { "padding": 4 } },
    "panel": { "variant": "pixel", "style": { "borderWidth": 2 } },
    "foot": { "style": { "terminalFontSize": 12 } }
  }
}
```

Themes without colour overrides inherit preset colours and the independent
neutral default palette for unspecified tokens. Existing complete palettes
remain unchanged. The optional per-component colors table
overrides semantic colours. Only the default variant of an existing app
adapter is supported; future shell variant identifiers are recorded as data
and do not yet render. Hyprland and Foot consume their supported style tokens;
Yazi and Zed consume their supported colour tokens only. GTK/Qt icon and
application styling, graphical theme settings, pixel-art dock, industrial
panel, and login/lock styling are still deferred. The example is not an
installed theme or a claim of pixel-art assets.

Place additional valid WebP files in wallpapers/ with a lowercase ID and
a maximum 20 MiB per file; Chezmoi discovers these automatically. Themes
must reference an existing wallpaper. Use --wallpaper <id> to set a persistent
independent override, or --wallpaper default to use the selected theme's
default image. Wallpaper palette generation samples the chosen file and
does not infer material, shape, font or layout. Window rounding (windowRadius, default 5 px) is independent of the shared
UI radius. Hyprland inner and outer gaps default to 3 and 5 px respectively;
these tokens can be overridden per theme or Hyprland component.
The generated active.json
is a read-only consumer contract, not a source of truth.

All source images are decoded with ImageMagick before deployment. Style
values are bounded for geometry and type checking; colour strings accept the complete #RRGGBB range without contrast restrictions. Settings also use the exact configured colours and opacity; recovery bounds protect geometry only. Visual testing remains required. Asset validation caches decoded byte inputs within
one process only; no persistent cache. Use the central sync transaction,
not direct edits of deployed appearance.json or app files.

## Presets

Named JSON profiles in presets/ may supply style, components, colors, wallpaper and panel. Themes select a preset (minimal by default) and override individual keys. The default palette, preset and theme resolve all 13 semantic colors in that order. Panel keys inherit linux/quickshell/panel.json; theme panel keys override preset panel keys. Removing an override restores inheritance. Explicit wallpaper selection takes precedence. The existing panel baseline is unchanged.

## Independent interaction profiles

Each theme can override its inherited preset's `style`, `colors`, `panel` and `components`. The `hover`, `tooltip`, `capture` and `notifications` component profiles accept partial style and color overrides. For example, set `"components": {"hover": {"style": {"radius": 0}}, "tooltip": {"style": {"radius": 0, "backgroundOpacity": 1.0}}}` in one theme JSON to give only that theme square interactions. The live panel reads the active appearance's panel data. Shared controls must consume these profiles rather than hardcode appearance.

## Stage 11B: active theme editor

Super+I → Appearance opens separate horizontal theme and preset card browsers, with wallpaper,
colour swatches and font previews and the selected profile controls underneath. Select Whole theme or an individual component for style
and colour overrides. Edit a value, Preview to resolve and temporarily apply
it to Quickshell, or Apply to write the active theme's JSON source and deploy
through the existing Chezmoi transaction. Explicit Apply saves directly and keeps the settings open; only closing dirty settings prompts for confirmation. Reset removes the individual
override (and restores its preset or default colour). Reset to preset defaults
removes all theme-level style, colour, panel, wallpaper and component overrides
(including component variants), preserving the theme name and selected preset.
Both reset actions are drafts: live preview, Apply and Clear changes use the same
transaction as ordinary edits. Independent preset edits are not reset. A theme
with no explicit or preset wallpaper uses its own named asset if available,
otherwise the F40 baseline wallpaper. An explicit session wallpaper override
continues to take precedence.
Cancel edits or choose Discard from the unsaved-changes dialogue to restore the previous shell and supported live adapter appearance.

The editor uses the source checkout at ~/configs, as the existing theme
selector does. It validates candidate values and colour syntax with the existing
resolver, preserves other themes and checks the source digest and active
theme before a write. Source file edits are atomic and restored if the
file-deployment transaction fails; an abrupt process/system crash across
both source and home transactions requires manual source review and the
existing deployment recovery. No automatic Git commit/push. Review local
theme source changes before pulling future revisions.

Live preview updates the running shell, supported Hyprland window and layer
properties, Foot colours and wallpaper. Selected Foot, Yazi and Zed theme
configs are rendered through their regular adapters and temporarily overlaid
with a private recovery journal; Cancel restores them, Apply restores them
before the normal deployment, and external edits are never overwritten.
Existing clients respond only to their supported live reload mechanisms:
Foot fonts/padding/opacity in existing windows, native GTK/Qt palettes and
native application icon settings are not universally live. The shell resolves installed launcher and notification icons in place, including theme inheritance, without a restart. Installed Hyprcursor and XCursor themes (including Bibata) update through the native setcursor cursor-manager reload without restarting the shell. GTK cursor size and compatible XCursor theme changes use GSettings; clients that cache private cursors may still need reopening. Preview and Discard use the same differential adapter; startup and deployment refresh restore committed cursor values.

Theme/appearance-only Apply sends resolved runtime data to the existing
Quickshell instance without restarting it or reloading Hyprland wholesale.
Native settings are applied differentially. Actual shell code changes still
require a scoped restart. The shell icon resolver updates its named application icons without changing the startup pragma at runtime. If refresh fails, the source and deployed files remain
committed and the error is retained in
~/.configs-rework-state/appearance-refresh-error.txt.
Wallpaper-derived palettes override fixed base colours while in wallpaper
mode. Appearance offers separate New theme and New preset actions in the profile browser.
A new preset begins with shared defaults; a new theme has only its name,
chosen preset and wallpaper, with no copied overrides. Select any existing theme or preset to edit its own fields, then Apply. A single click does not activate a theme; double-click or Use theme activates it. Changes to inactive themes and unused presets do not alter the active desktop. A separately selected session wallpaper override is preserved. Duplication, rename and protected deletion
remain available. Specialized terminal/Fastfetch controls remain separate work.

Default hover no longer forces radius 100. Shared controls retain their
normal component radius unless a theme explicitly defines a hover profile.

## Starship split Powerline

Appearance → Style → Scope → Starship exposes **Prompt gradient** (foreground,
background, light, dark) and **Prompt gradient increment** (0–33%). Whole-theme
and preset edits also inherit into Starship. The default is foreground at 15
percentage points per visible segment, starting from the resolved accent at
both outer edges. Starship's Colours scope can independently override accent,
foreground (text), background, and error red. The generated colours use
automatic black/white text contrast. Preview/Discard and Apply use the same
reversible deployment adapter as Foot, Yazi and Zed. Foot reserves extended
ANSI palette entries 240–248 for the four segment background/text pairs and
error symbol. The startup Foot configuration and the live OSC palette writer
use the same resolved colours; switching, previewing, applying and cancelling
theme or gradient changes recolours existing indexed prompt cells without
redrawing the command. Previously rendered truecolour prompts need one Enter
after migration. Other selected terminals retain RGB rendering on prompt redraw.
Applications explicitly using ANSI entries 240–248 will also use the reserved
theme colours; the standard 16 ANSI entries remain as before. The outer caps
are rounded, with angled separators and inward arrows.

The selected Starship module deploys its main config, native data config and
Powerline composer through the existing manifest. The native Starship modules
detect languages and Git state, while the composer only formats the returned
visible groups. The right-hand Git section is aligned on the first line, not
Zsh's second-line RPROMPT. If the terminal is too narrow for both sides, Git
moves to its own line rather than hiding indicators. The usual layout has two
lines. No additional packages: Python, Git, Starship and the Nerd Font are
already listed by the selected desktop's installer.

## Native application dark defaults

Application appearance defaults are independent of the personal theme profiles.
A successful live home deployment and Hyprland session startup apply the
per-user GNOME/portal dark preference, GTK dark preferences and Qt6ct's Fusion
dark palette. Only the relevant INI keys are updated; existing icon, cursor,
font and other settings are retained. No elevated privileges or new packages
are required. Applications using their own explicit theme may not follow the
system preference; reopen existing applications to pick up Qt/GTK defaults.
