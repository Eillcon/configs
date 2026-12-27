# Stage 7: personal shell foundation

Only the implemented core singletons, 26 historical components and the lazy
preview are deployed. The explicit deploy.toml allowlist excludes every
unimplemented original placeholder (services, panel, island, launcher,
notifications, settings, lock, capture etc.). No production surfaces or
reserved shell shortcuts become active. The preview uses the original shared
appearance and demonstration controls; it is not yet a theme picker,
system control centre, or recreation of the earlier Impasto desktop.

Chezmoi generates core/Settings.qml from the central resolver, shortcut
registry and active appearance; the source is not a separately edited
settings file. The revision covers generated data and deployed shell sources.
Commands.argv uses the resolver's full argument vectors. Style/Theme expose
per-component resolved tokens for future explicit variants, without claiming
that a pixel-art or industrial variant has already been rendered.

Hyprland starts the shell via the named path in its startup event; the same
idempotent helper runs when real-home apply completes. It checks IPC revision and restarts only the identified personal
configuration when the revision changes. Quickshell file watching is disabled:
atomic Settings.qml replacement did not trigger a reload in the VM, and
watching files during a multi-file transaction can load incomplete data.
The explicit restart follows the committed file transaction. It uses a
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
status, actual lazy surface loading, close/reopen, generated theme restart via the same production lifecycle helper,
reopen after restart, and scoped process/IPC cleanup. If absent or outside Wayland,
this runtime test is skipped, not counted as a pass. Then deploy to the VM's
real home and use:

    qs ipc -c personal call desktop status
    qs ipc -c personal call desktop togglePreview

Check buttons, both tabs, search filter, slider, toggle, non-interactive shortcut rows,
Escape, close/reopen and actual readability/size/blur. Review logs if needed:

    qs log -c personal

Repeat normal sync with a different theme; status should report the new
theme/revision, then reopen the preview to confirm colors. The preview may
close/reset during a shell restart (no persistent demonstration state).
Test logout/login and one intended shell instance. Rendering and actual
keyboard/mouse behavior are not verified by static tests.

References: https://quickshell.org/docs/v0.3.1/types/Quickshell/LazyLoader/ ,
https://quickshell.org/docs/v0.3.1/types/Quickshell/PanelWindow/ ,
https://quickshell.org/docs/v0.3.2/types/Quickshell.Io/IpcHandler/ ,
https://manpages.debian.org/unstable/quickshell/qs.1.en.html ,
https://wiki.hypr.land/configuring/core/autostart/ .

Quickshell reported it was built against Qt 6.12.0 but running with Qt 6.12.1 on the VM. This package ABI warning is distinct from the reproducible stale-revision failure; check installed Quickshell/Qt package versions and use a full supported repository upgrade when a matching build is available. Do not downgrade libraries or silently ignore the warning.
