# Personal shell: Stage 7 foundation and Stage 8A resting bar

The Stage 7 foundation deploys the implemented core singletons, 26 historical
components and lazy preview. Stage 8A additionally deploys the resting panel
and island only. The explicit deploy.toml allowlist excludes unimplemented
services, launcher, notifications, settings, lock, capture, etc. No reserved
shortcut becomes active. The preview uses the original shared
appearance and demonstration controls; it is not yet a theme picker,
system control centre, or recreation of the earlier Impasto desktop.

Chezmoi generates core/Settings.qml from the central resolver, shortcut
registry and active appearance; the source is not a separately edited
settings file. The revision covers generated data and deployed shell sources.
Commands.argv uses the resolver's full argument vectors. Style/Theme expose
per-component resolved tokens for future explicit variants, without claiming
that a pixel-art or industrial variant has already been rendered.

Hyprland starts the shell via the named path in its startup event; the same
idempotent helper runs when real-home apply completes. Compatible code accepts
committed runtime data by IPC; theme-only changes preserve the shell instance
and open surfaces, with no wholesale compositor reload. Actual code revision
changes restart only the identified personal configuration. Quickshell file
watching is disabled because watching files during a multi-file transaction
can load incomplete data. The scoped restart uses a
private per-config runtime lock and qs -n to
prevent duplicate starts. It never indiscriminately kills other shells.
The shutdown handler requests path-filtered stop; logout cleanup is still a
VM test, not a guarantee. If the live reload or shell readiness fails, the file
transaction is already committed and the error is reported. No persistent
custom supervisor or automatic desktop lock is installed.

The preview is a single screen-bounded, lazy layer surface without screen
space reservation. The first screen is used for this foundation, not a final
multi-monitor UX choice. Escape after focus, close button or IPC close
dismisses it. The preview's visual controls are local demonstrations.
Canvas inputs should be assigned new arrays, not mutated in place; canvases
repaint on resize and guard nonfinite values. No independent polling loops or
system services are active.

Actual Wayland test: run check.sh from Foot in the existing VM session. The
test launches a temporary path-filtered Quickshell configuration and verifies
status, actual lazy surface loading, close/reopen, actual panel/settings live
style, in-place theme data updates with the same instance identity, actual code
revision restart via the production lifecycle helper, and scoped cleanup. If absent or outside Wayland,
this runtime test is skipped, not counted as a pass. Then deploy to the VM's
real home and use:

    qs ipc -c personal call desktop status
    qs ipc -c personal call desktop togglePreview

Check buttons, both tabs, search filter, slider, toggle, non-interactive shortcut rows,
Escape, close/reopen and actual readability/size/blur. Review logs if needed:

    qs log -c personal

Repeat normal sync with a different theme; status should report the new
theme/revision and the same shellInstance; open surfaces and the bar should
remain present throughout the change.
Test logout/login and one intended shell instance. Rendering and actual
keyboard/mouse behavior are not verified by static tests.

References: https://quickshell.org/docs/v0.3.1/types/Quickshell/LazyLoader/ ,
https://quickshell.org/docs/v0.3.1/types/Quickshell/PanelWindow/ ,
https://quickshell.org/docs/v0.3.2/types/Quickshell.Io/IpcHandler/ ,
https://manpages.debian.org/unstable/quickshell/qs.1.en.html ,
https://wiki.hypr.land/configuring/core/autostart/ .

Quickshell reported it was built against Qt 6.12.0 but running with Qt 6.12.1 on the VM. This package ABI warning is distinct from the reproducible stale-revision failure; check installed Quickshell/Qt package versions and use a full supported repository upgrade when a matching build is available. Do not downgrade libraries or silently ignore the warning.

## Stage 8A — resting grouped bar

The saved Impasto settings in Eillcon/old_configs at ec33d2d were the reference:
24 px high, 3 px side margin, grouped capsules, attached island, HH:mm and
date, workspace dots, tray on the left. The recovered source specifies a
240 px resting island, 6 px notch fillets, 0.60 bar opacity and 8 px spacing.
`panel.json` is the validated source for these baseline values; Chezmoi generates
the panel object and includes it in the revision. Theme-specific panel/island
style and color overrides can change opacity, radius and font; no new visual
variant (including Impasto refraction) claimed. Ordinary compositor blur is
opted out if either component or compositor disables it.

Each screen has one height-bounded top layer; the clock is centred on the
screen, not relative to the side groups. In the saved grouped arrangement
the left and right groups sit 8 px from the island edges, not the screen
edges. Side capsules start 3 px down and are 21 px high; the workspace marks
use the reference 6/22 px geometry. See audit/stage8-layout-reference.md. Workspace IDs derive from the current
native shortcuts. The left group exposes real workspace state and system tray
icons, with tray overflow hidden on narrow screens (no overflow menu yet).
The right group displays the real default PipeWire sink and toggles mute.
No polling subprocess, fake notification count, network status or activity
data. Notification, split/layout, network, Bluetooth, animated media/timer
activities, full island expansion and refraction are **not** implemented in
this first slice. Do not call this the completed Impasto layout.

Actual test uses a temporary config with a hidden, non-reserving bar and no
tray registration; it checks construction, revision and item geometry (center,
gaps, inset and side height). Real visual and
interaction gate: apply/verify in the VM, inspect the top panel, switch numbered
workspaces via keyboard and mouse, confirm clock centre and no overlap,
verify sound/mute and real tray items if available, switch themes and inspect
`qs ipc -c personal call desktop status`. Confirm the 24 px reservation with
a tiled window. Check `qs log -c personal` for errors. Multi-screen/hotplug
and real performance still require hardware tests.

## Stage 8B — connectivity capsule
Saved barRight is notifications, split, network, bluetooth, volume. The split
separates the notification capsule from the connectivity capsule. The latter
now includes the original icon-plus-figure chips in the saved order and uses
the reference 4 px shared capsule pad, 8 px (11 when alone) chip padding, 5 px
figure spacing and 11 px symbol/figure sizing. NetworkManager, BlueZ and
PipeWire provide live event-driven state; no subprocess polling or new
packages. A disconnected network remains visible, Bluetooth is hidden when
no adapter exists, volume is hidden until the sink is ready. Network and
Bluetooth are read-only in this slice; volume click retains the existing
mute action. Labels elide if space is limited. Bluetooth device label shows
its device name, not an address; if unnamed the count is shown.

The older Impasto NetworkService referenced DeviceType.Ethernet; the documented
Quickshell 0.3.2 enum is DeviceType.Wired. The live test cross-checks a connected
link against nmcli when available without changing network state. Notification
server ownership, history, presentation and expanded island controls remain
deferred; no placeholder count or silent notification capture.

## Stage 11A: central settings

Super+I opens the settings window on the focused output (fallback first).
The sidebar shows active appearance, output/workspace, role selections and
the configured shortcut registry, including reserved bindings. Appearance
links to the existing theme picker. This is the read-only navigation and
integration foundation, not a configuration editor. It does not create
another settings store or change configuration. Escape, Close, the global
toggle, or clicking outside dismiss the window; its current category is retained
for the running shell session. Editors and validated live persistence follow
in Stage 11B–E.

VM checkpoint, from the repository root:

```sh
git pull --ff-only
./linux/check.sh --require-chezmoi
./linux/sync.sh --home --apply
./linux/sync.sh --home --verify
qs ipc -c personal call settings toggle
qs ipc -c personal call desktop status
```

Check that the settings window opens, the status reports settings and
settingsReady, the four categories show real values, Super+I/Escape/close
dismiss it and reopen on the last category, and opening the launcher, power
menu, clipboard, capture, theme picker, or another interactive panel replaces
it. Confirm the same layout on a second theme. No additional packages are
required. Actual Wayland rendering, keyboard focus, and multi-output behavior
remain VM verification gates.
