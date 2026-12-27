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
  "style": { "radius": 0, "blurEnabled": false, "animationMs": 0 },
  "components": {
    "dock": { "variant": "pixel", "style": { "padding": 4 } },
    "panel": { "variant": "pixel", "style": { "borderWidth": 2 } },
    "foot": { "style": { "terminalFontSize": 12 } }
  }
}
```

This excerpt must also contain the full 13-key colors object from an existing
theme (edit a copy of f40.json). The optional per-component colors table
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
does not infer material, shape, font or layout. The generated active.json
is a read-only consumer contract, not a source of truth.

All source images are decoded with ImageMagick before deployment. Style
and color values are bounded and checked, including contrast against opaque
backgrounds; translucent backgrounds and app-specific syntax states still
require visual testing. Asset validation caches decoded byte inputs within
one process only; no persistent cache. Use the central sync transaction,
not direct edits of deployed appearance.json or app files.

### Native acrylic glass

Hyprland 0.57's native acrylic blur variant provides refraction with no
additional shell process. Shared style defaults now choose acrylic with
16 px refraction, 0.65 clarity, 32 px edge width and 0.015 chromatic
aberration; these are initial tuning values, not copied from the historical
snapshot. Per-theme or Hyprland-component style overrides can select
`blurVariant: "kawase"` for cheaper conventional blur, set
`blurRefraction: 0` for no displacement, or disable blur entirely.
The valid ranges follow Hyprland 0.57's configuration reference:
https://wiki.hypr.land/0.57.0/configuring/core/config-options/#acrylic .
The effect is visible only on surfaces that are translucent and request
blur; opaque apps remain opaque for readability. Actual appearance and
GPU cost need VM and physical hardware verification.
