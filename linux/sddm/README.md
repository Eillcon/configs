# Personal SDDM login

The Qt 6 greeter mirrors the Quickshell locker: active wallpaper with the same
crop and dim layer; centred 112 px clock / 26 px date, hidden 320×54 password
pill, 5 px masked-dot spacing, and the actual shared IslandBackground.qml
silhouette with the resolved lock-island colour, opacity, radius and font.
SDDM has no logged-in MPRIS or audio session, so its island is a static lock
glyph. The separate bottom bar provides user selection/manual entry, session
selection, supported keyboard layouts, sign-in and confirmed power actions.
It uses SDDM's user/session models and authentication proxy, not a separate PAM
stack. Passwords are not persisted by the theme. Existing lock and power
bindings, boot settings, PAM and SDDM service backend are unchanged.

## VM acceptance

From the **normal user's graphical session**:

```sh
cd ~/configs
git pull --ff-only
./linux/sync.sh --home --apply
python3 -m unittest discover -s linux/tests -p test_sddm_theme.py -v
python3 linux/tools/sddm_theme.py --preview
```

Test mode does not authenticate or perform power actions. Use a dummy password
and close the preview (Alt+Q in Hyprland, or Ctrl+C in the launching terminal).
Compare the wallpaper, clock, date, island edges and password spacing with
Super+L; test user/session selection, available keyboard layouts, mouse and
Tab/Enter navigation, and power confirmation. Then:

```sh
python3 linux/tools/sddm_theme.py --apply
python3 linux/tools/sddm_theme.py --verify
```

Log out using the normal desktop power menu only once the preview is correct.
Choose Hyprland (UWSM), check login with the normal password, test a wrong password
once (avoid triggering the existing PAM policy), and confirm Super+L still works.
Test restart/shutdown/suspend only if desired after successful login.

## Installation and recovery

The package installer already installs SDDM, Qt 6 image formats, the system
Nerd Font and ImageMagick. Its session_setup.py calls this theme publisher before
enabling SDDM, and install --verify checks the published theme. Normal home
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
python3 linux/tools/sddm_theme.py --rollback
sudo systemctl restart sddm
```

If the repository script is unavailable, remove only the managed drop-in
(`sudo rm /etc/sddm.conf.d/90-configs-lock.conf`) and restart SDDM from the TTY.
Stock theme and earlier config files stay intact. No boot entry or kernel change.

Automated tests cover deterministic builds, wallpaper selection, shared island
geometry, unsafe state, and conflict/ownership checks. SDDM/Hyprland runtime and
visual acceptance require the Arch VM.
