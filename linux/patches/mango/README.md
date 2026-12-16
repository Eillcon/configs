# Native workspace overview number selection

This optional compositor source patch adds unmodified 1–9 inside the existing
workspace overview. It calls the same native close-and-focus function used by
mouse selection, only for tags which have a preview. Normal typing and
ordinary Super+number workspace bindings remain unchanged. No key mode,
keyboard monitor, daemon or replacement overview is needed.

The patch context was checked against upstream Mango 0.19.0 and main on
16 December 2026. It has not been compiled or tested against the installed VM
package. The package version and packaging source must be established first.

From a clean checkout of the matching Mango source:
```sh
git apply --check ~/Projects/configs/linux/patches/mango/workspace-overview-numbers.patch
git apply ~/Projects/configs/linux/patches/mango/workspace-overview-numbers.patch
```

Integrate into the reviewed Arch package build, preserving its dependencies,
build options and a stock rollback package. Do not replace the system Mango
binary manually, rebuild/install automatically from bootstrap, or change the
physical host. A custom package requires approval. Keep the normal stock
Super+Tab overview and its existing arrow/Enter/mouse behaviour until tested.

Acceptance: from workspace 1 open Super+Tab and release Super; press 3 and
confirm the overview closes on workspace 3. Repeat for empty and occupied
workspaces, all numbers 1–9, mouse click/drag, arrow/Enter and Escape. Outside
the overview, typing digits must still reach the active app. Test with
animations on/off and on each available monitor. Verify the fallback session
and the stock-package rollback before considering deployment.
