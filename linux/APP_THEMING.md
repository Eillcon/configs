# Coordinated application palettes

The existing C theme engine is the sole palette generator. Every apply/reload
publishes GTK3, GTK4/libadwaita, Qt6ct and Brave theme files inside
`~/.config/themes` in the same transaction as the desktop. Yazi and Zed
keep their existing opt-in markers. No application profile, settings file or
process is modified by the new adapters. No package or daemon is added.

## GTK3 / GTK4

In the normal session, after bootstrap, inspect any existing
`~/.config/gtk-3.0/gtk.css` and `~/.config/gtk-4.0/gtk.css`.
If the file does not exist, create it with the corresponding import:

```sh
# Never overwrite an existing stylesheet; use an explicit manual merge instead.
( set -C; printf '%s\n' '@import url("../themes/gtk3.css");' > ~/.config/gtk-3.0/gtk.css )
( set -C; printf '%s\n' '@import url("../themes/gtk4.css");' > ~/.config/gtk-4.0/gtk.css )
```

For existing files, back them up and insert the import at the beginning
manually; conflicting rules may override the generated palette. GTK4 has
legacy named colours and modern window-scoped libadwaita variables. This is
a colour adapter, not a replacement widget theme. Reopen apps when necessary.
If an app renders incorrectly, remove only the added import and restart
that app. Existing dark-preference settings remain unchanged.

## Qt

If Qt6ct is already installed or chosen separately, create its real user
colour-scheme directory, and link the generated palette under a dedicated name
(refuses an existing destination):

```sh
mkdir -p ~/.config/qt6ct/colors
ln -s "$HOME/.config/themes/qt6ct.conf" ~/.config/qt6ct/colors/configs-desktop.conf
```

Open qt6ct with `QT_QPA_PLATFORMTHEME=qt6ct qt6ct`, select the custom
Configs Desktop scheme, use a compatible widget style such as Fusion,
and test with `QT_QPA_PLATFORMTHEME=qt6ct your-qt-app`.
Only set the platform-theme variable for the normal desktop session after
testing. Qt6ct is optional and has not been added to the package manifest.
Qt Quick applications and applications using their own styles may not
follow the widget palette. Qt5 requires its own platform integration.

## Brave

The generated browser theme is
`~/.config/themes/.brave-theme/manifest.json`. In Brave, test loading the
directory through brave://extensions (Developer mode, Load unpacked).
A Chromium theme changes browser chrome, not websites; the browser may
cache the installed theme. Reload/reapply explicitly after desktop theme
changes as needed. Do not modify Preferences, Secure Preferences, profile
databases or close browser sessions automatically. If the installed Brave
version does not accept an unpacked theme, use the browser's native
GTK appearance if available or the built-in appearance selector. A live
browser theme API has not been established.

## Zed and Yazi

Follow [Zed](../zed/README.md) and [Yazi](../yazi/README.md) to enable their
existing opt-in adapters. Select the generated Zed theme once. Reopen/reselect
if a selected theme does not update live. Reopen Yazi if needed.

## Validation

Switch through F40, ISS and Pantheon. Test actual GTK3, GTK4/libadwaita,
Qt Widgets, browser, editor and file manager windows. Check text,
selection, focus, tooltips and disabled widgets; take before/after
measurements. A correct generated file alone is not proof of live rendering.
For display-manager theming, inspect the actual login manager and its
system-level configuration separately; do not modify it from the user
theme engine. Hyprlock already uses the shared theme on next invocation.
