# Personal SDDM login

The Qt 6 greeter mirrors the Quickshell locker: active wallpaper with the same
crop and dim layer; centred 112 px clock / 26 px date, hidden 320×54 password
pill, 5 px masked-dot spacing, shared wallpaper-only PasswordBackdrop.qml blur,
and the actual shared IslandBackground.qml
silhouette with the resolved lock-island colour, opacity, radius and font.
SDDM has no logged-in MPRIS or audio session, so its island is a static lock
glyph. The separate bottom bar provides user and session dropdowns and confirmed
power icons. Enter submits the password; the keyboard layout follows the greeter's
system configuration (no layout selector).
It uses SDDM's user/session models and authentication proxy, not a separate PAM
stack. Passwords are not persisted by the theme. Existing lock and power
bindings, boot settings, PAM and SDDM service backend are unchanged.

## VM acceptance

From the **normal user's graphical session**:

```sh
cd ~/configs
git pull --ff-only
./linux/sync.sh --home --apply
python3 -m unittest discover -s linux/tests -p 'test_sddm*.py' -v
python3 linux/tools/sddm_theme.py --preview
```

Test mode does not authenticate or perform power actions. Use a dummy password
and close the preview (Alt+Q in Hyprland, or Ctrl+C in the launching terminal).
Compare the wallpaper, clock, date, island edges and password spacing with
Super+L; type and erase dummy password characters to compare the rounded blur
with the island tint, confirm the pill appears as soon as the first dot is entered, disappears after
erasing the last dot, and the dots remain sharp.
The wallpaper-only Qt Quick blur uses the dock's theme enable/size/pass and opacity
values, but its kernel approximates the compositor blur rather than duplicating it.
Test user/session selection, mouse and Tab/Enter navigation, and power
confirmation. Check the expected system keyboard layout with `localectl status`
before logging out; verify symbol keys with dummy input in the preview. Then:

```sh
# The fresh installer includes xorg-xrandr in the VM profile.
# On an already installed VM, install it if it is missing.
pacman -Q xorg-xrandr || sudo pacman -S --needed xorg-xrandr
python3 linux/tools/sddm_theme.py --apply
python3 linux/tools/sddm_theme.py --verify
python3 linux/tools/sddm_display.py --profile vm --apply
python3 linux/tools/sddm_display.py --profile vm --verify
```

Log out using the normal desktop power menu only once the preview is correct.
Choose Hyprland (UWSM), check login with the normal password, test a wrong password
once (avoid triggering the existing PAM policy), and confirm Super+L still works.
Test restart/shutdown only after successful login. VM suspend/resume remains
unverified; keep a recovery snapshot before testing it.

### Boot and greeter display follow-up

The 2026-12-31 VM recording shows a 16:10 greeter and a 16:9 desktop; the VM
Hyprland profile explicitly selects 1920x1080 at scale 1, whereas the greeter has
its own display server. The island geometry is already shared with the locker.
The VM journal confirms the X11 greeter backend and the system keyboard layout
is already GB. The VM-only display adapter reads the saved single-output,
scale-1 mode from hardware/vm/monitors.lua, discovers the actual X11 connector
and uses its advertised mode list. If the saved mode is unavailable or unset,
it uses the monitor's preferred mode; if the query or request fails, it
preserves a working greeter. The stock Xsetup still runs. Physical profiles
retain the display server's preferred modes and multiple VM outputs are left
untouched. Custom backends, hooks or unsupported VM layouts are refused;
there is no new physical multi-monitor or per-monitor scaling adapter.
Reapply the display adapter after changing the saved VM monitor configuration.

After logout/login or reboot, inspect the actual greeter decision:

```sh
journalctl -b -t configs-sddm-display --no-pager
```

The expected VM result is the saved mode selected on its detected connector.
The Plymouth start/quit services complete within about one second according to
the supplied journal. A graphical splash is not visible in the recording;
renderer, initramfs and handoff remain unverified. Do not remove recovery
kernel entries.

## Installation and recovery

The package installer already installs SDDM, Qt 6 image formats, the system
Nerd Font and ImageMagick. Its session_setup.py calls this theme publisher before
enabling SDDM, and install --verify checks the published theme. The installer
passes the selected hardware profile to the separate display adapter; it uses
root-owned versioned Xsetup assets and /etc/sddm.conf.d/89-configs-vm-display.conf. Normal home
deployment remains Chezmoi-managed; the privileged greeter is deliberately not
deployed into the home or exposed to GUI previews. The publisher reads the saved
committed theme/palette/wallpaper selection (F40/fixed before the first home
deployment), resolves it with the same appearance generator, copies the validated
WebP and QML to a content-addressed root-owned directory, and atomically selects
it using /etc/sddm.conf.d/90-configs-lock.conf. No symlink to the home, passwordless
sudo rule, service restart or custom authentication. A conflicting higher-priority
theme or custom theme directory is refused; review manually rather than overwrite.
Old published theme directories are retained so any running greeter remains valid.

After changing the desktop theme or wallpaper, run the explicit --apply command
again to publish the committed selection; the greeter updates on the next login
screen. Live desktop previews do not affect the system greeter.

If login fails, switch to a TTY (Ctrl+Alt+F2 or F3) and log in. Restore SDDM's
pre-existing theme configuration, then restart SDDM **only from the TTY after
saving any graphical work**:

```sh
cd ~/configs
python3 linux/tools/sddm_display.py --rollback
python3 linux/tools/sddm_theme.py --rollback
sudo systemctl restart sddm
```

If the repository script is unavailable, remove only the managed drop-ins
(`sudo rm -f /etc/sddm.conf.d/89-configs-vm-display.conf /etc/sddm.conf.d/90-configs-lock.conf`)
and restart SDDM from the TTY.
Stock theme and earlier config files stay intact. No boot entry or kernel change.

Automated tests cover deterministic builds, wallpaper selection, shared island
geometry, unsafe state, and conflict/ownership checks. SDDM/Hyprland runtime and
visual acceptance require the Arch VM.
