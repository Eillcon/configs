# Noctalia v5 trial — legacy shell preview and fresh Umbriel VM
Legacy preview only: evaluate native Noctalia v5.8 on existing Hyprland VM, without switching the selected compositor, installer, app role manifest, or existing shell on main. Source: old_configs experimental/plugin-approach acd2ac735e31db34f9303690c33cab353586798c, especially linux/desktop/noctalia/config.toml. Current appearance resolver remains authoritative. The exact morphing island and refraction are not implemented in this trial.

## Run (VM only)
Take a VM snapshot. In the existing running personal Hyprland desktop (not the archived Impasto session), install the Arch official package via a full update after reviewing normal updates:
```sh
sudo pacman -Syu --needed noctalia
noctalia --version
bash linux/noctalia/trial.sh --theme f40
```
Use v5.8; other versions require validation. Script makes an isolated runtime directory, validates generated TOML with the installed binary, stops the named personal shell only, starts Noctalia in foreground child, and restores the old shell when it exits/Ctrl+C. It never deploys configs into real home, installs anything, changes compositor/keybindings, or sets an autostart. It assumes there is no other shell providing notification/clipboard/lock; do not run alongside archived Impasto or other notification daemons. Native wallpaper disabled (current wallpaper retained), app templates and external colour sync disabled, plugins disabled/no auto-updates, lock and clipboard history disabled until separate safety testing. **Do not suspend/lock during the preview; keep a TTY recovery route.** The standard Noctalia cache/log location may still be used.

Test launcher via icon, control centre, Wi-Fi, Bluetooth, volume, tray, notifications, fullscreen and geometry. Noctalia still displays all configured workspaces rather than minimum-four behavior. Control center icon is temporary for click testing; permanent shortcuts remain as-is. To test another existing theme, exit Ctrl+C first, switch the existing desktop wallpaper with its established theme workflow if desired, then run `bash linux/noctalia/trial.sh --theme iss` or `--theme pantheon`. Shell-only theme switching intentionally leaves existing compositor/terminal/app theme and wallpaper untouched. True theme variants are not implemented yet; resolved common and panel tokens are mapped. The old bar shape is approximated by one inset grouped bar, not a true morphing island.

Recovery if the terminal closes uncleanly: exit Noctalia via the trial terminal or by identifying its specific process, then from Foot run `bash ~/.config/quickshell/personal/session.sh start`. If necessary use a separate TTY and restart the graphical session. No user configs were rewritten by the trial script. Do not start two shells in the same session.

## Acceptance gate
Static generator test: F40/ISS/Pantheon render valid TOML and palette JSON from existing source. Installed binary must validate config on VM; no live render, GPU performance, lock, or integration test performed in the cloud. Before integrating via normal installer, record screenshots, PSS/CPU/GPU and core workflow evidence; then add component selection and package manifest mapping, IPC bindings, transactional config generator, visual theme picker and reviewed plugins individually. Do not enable a second clipboard, notification, polkit or wallpaper owner. Never replace working app theme adapters with independent Noctalia writers. Preserve original repository and existing Quickshell module.

Noctalia references: https://docs.noctalia.dev/noctalia/v5.8.0/configuration/ and https://docs.noctalia.dev/noctalia/v5.8.0/bar/.

## Clean Arch VM — Umbriel 1.1.0 + Noctalia 5.8.0 (recommended trial)

From the normal user's local TTY, no existing compositor required:
```sh
sudo pacman -Syu --needed git python
git clone --branch experimental/noctalia https://github.com/Eillcon/configs.git ~/configs
cd ~/configs
bash linux/noctalia/fresh.sh --install
bash linux/noctalia/fresh.sh --theme f40
```

The installer reads `arch.trials.noctalia` in the central package manifest. It installs official Arch packages only, including Umbriel, its portal, Noctalia, Foot, Zsh and Yazi. It performs a normal full package upgrade, not the production installer; it does not change kernel selection, bootloader, login manager, or enable system services. The legacy Hyprland preview and production candidate remain intact. No Hyprland is installed by this trial. Brave is not installed because the trial deliberately avoids the AUR; the existing browser binding only works if Brave is installed separately.

The launcher detects the single connected DRM connector (or accepts `UMBRIEL_OUTPUT=Virtual-1` if explicitly needed), generates disposable Umbriel/Noctalia/Foot configs, then validates them with both installed compositor and shell binaries before starting `umbriel -c ...` directly. Umbriel 1.1.0's systemd-managed `start-umbriel` path discards the explicit config argument; the direct binary preserves the isolated configuration. The trial does not use the managed user service lifecycle. Exact tested source versions: [Umbriel v1.1.0](https://github.com/noctalia-dev/umbriel/tree/v1.1.0), [Noctalia v5.8.0](https://github.com/noctalia-dev/noctalia-shell/tree/v5.8.0). Both are in Arch Extra for x86_64. Stop if release versions differ. The trial uses preferred output mode; configure VM graphics/resolution in the VM first. No real home configuration is deployed. Normal compositor/log/cache/application state may still be written; use a snapshot.

### Keybindings and deviations

The adapter reads `linux/shortcuts.json` rather than overriding the production registry. Existing approved chords for close, force close, fullscreen, maximize, floating, focus/move/resize, workspace switching and move/follow, scratchpad, monitor focus/move/swap, media/audio and brightness are mapped to Umbriel/Noctalia actions. Native window minimize only works for eligible windows (not all tiled windows). Layout split flip applies to Dwindle; resize uses 5% increments with compositor-specific behavior. Noctalia's Alt+Tab hold switcher handles its own release; exact Impasto context routing is not reproduced. 

| Keys | Trial action |
|---|---|
| Super tap / Super+Space | Launcher |
| Super+Return / Super+E | Themed Foot + Zsh / Yazi |
| Super+Tab | Umbriel workspace overview |
| Alt+Tab / Alt+Shift+Tab | Noctalia window switcher |
| Super+Shift+Tab | Dwindle → Master → Scrolling → Stacking |
| Super+1…0 / Alt+1…0 / Alt+Shift+1…0 | Switch / move and follow / move without following |
| Super+I / Super+T | Noctalia settings / appearance settings (not the custom profile picker) |
| Super+comma / Super+N | Control center / notifications (comma substitutes for Super+Alt) |
| Super+H / Super+Shift+H | Native cheatsheet |
| Super+S / Print | Region screenshot |
| Super+Shift+E | Confirm exit to TTY |

Mouse drag/resize uses Umbriel's native Super+left/right drag rather than Alt+drag. Disabled/unmapped: clipboard, lock/suspend and power panel shortcuts, theme/palette live switching, stats, emoji, games, Zen, recording, shell restart, display power toggle, context-sensitive Impasto overlay keys. Caps Lock is passed through normally. Noctalia panels can be unavailable without active system services. Do not suspend or lock during testing. The existing theme resolver remains authoritative: use `--theme f40`, `--theme iss`, `--theme pantheon` (optionally `--palette wallpaper`) on relaunch, not Noctalia's independent theme edits. Umbriel supports per-theme `components.umbriel` style/color overrides through the existing preset resolver; layer animation disabled to avoid double animations, blur passes clamped to Umbriel's limit of eight. Settings floats using v1.1.0 fractional size syntax; Foot uses existing templates and theme tokens. True morphing island, refraction and unsupported per-component shell variants are not reproduced by this phase.

### VM acceptance

After launching, open Foot twice, run `umbriel workspaces` and `umbriel layers`, cycle all four layouts, verify numbered workspace and move bindings, Alt+Tab, launcher, settings, screenshots, wallpaper and transparency. Exit with Super+Shift+E. Repeat the launch for each theme. Record resource usage using `ps -C umbriel,noctalia -o pid,comm,rss,%cpu` and, for a more representative memory measurement, `grep -E "^(Pss|Private_)" /proc/$(pgrep -x umbriel)/smaps_rollup` (repeat for noctalia). Compare on the same VM at idle and under equivalent load; no measured GPU/CPU claim yet. If the compositor fails, capture the TTY error and Umbriel log. Production installer integration and live VM acceptance remain separate gates.

## Optional graphical login — Noctalia Greeter

This is a separate opt-in step after the TTY desktop has been tested. Save a clean
VM snapshot first. Boot to the normal user's TTY, with the repository at
`~/configs`, and run:

```bash
cd ~/configs
bash linux/noctalia/greeter.sh --install f40
sudo reboot
```

The installer selects the additional official greetd and noctalia-greeter packages
from the central manifest; it pins the audited greeter 1.7.3, compositor 1.1.0,
and shell 5.8.0 versions. It configures the packaged greeter compositor wrapper,
initializes the greeter state with the upstream helper, and enables greetd for
the next boot. No PAM edits, automatic login, other display-manager replacement,
or passwordless polkit rule. It refuses custom/active greetd sessions or existing
trial files. It registers **Personal Noctalia (Umbriel)** separately from the
stock Umbriel entry. Select that entry, not stock Umbriel. It launches the same
validated direct TTY script as the authenticated normal user; no user checkout
is executed as root. The selected theme is declared both for login and desktop,
with a copied wallpaper, full greeter palette, font and UK keyboard. Automatic
sync and greeter theme changes are deferred; declarative greeter settings win.
Do not suspend/lock or rely on the greeter as a lock screen.

If the login screen fails, use GNOME Boxes Send Key -> Ctrl+Alt+F3, log in, then:

```bash
sudo systemctl disable --now greetd.service
sudo systemctl set-default multi-user.target
sudo reboot
```

The manual launch still works. Logs: `journalctl -b -u greetd --no-pager` and
`~/.local/state/configs-noctalia/greeter-session.log`. Original greetd and greeter
config backups are in `/etc/greetd/*.configs-noctalia-backup`. The opt-in
installer intentionally refuses a second installation instead of overwriting
existing configuration; restore the pre-greeter snapshot for another clean
trial. Live login, logout, re-login and boot verification require the VM;
the host only verified config rendering/merge, package selection and syntax.

## Persistent experimental profile and theme switching

After confirming the greeter works, run these commands as the normal user from
Foot or a TTY, and then log out/re-login:

```bash
cd ~/configs
git pull --ff-only
bash linux/noctalia/profile.sh --install f40
```

The optional package set installs only python-tomlkit for style-preserving
offline GUI override updates. Enable generates and validates the persistent
profile once. The existing greeter session and fresh.sh automatically recognize
the opt-in profile, so no system login configuration changes are required.

The user-private root is `~/.local/share/configs-noctalia-profile/`, containing
generated Noctalia config, custom palettes, Umbriel and Foot configs in a separate
directory, Noctalia state/GUI overrides, data, and the selected/pending profile.
It is not in Git. Themes remain sourced from `linux/appearance/themes` and
shared preset/component styles. Noctalia's GUI changes to unrelated settings
survive login and theme changes. Do not manually edit generated files; use
Settings for behavior and the theme source for appearance. If you use additional
hand-written config files, they may override the generated theme.

Super+T opens a terminal-based theme picker in the persistent session. To switch
from a terminal, use:

```bash
bash ~/configs/linux/noctalia/profile.sh select iss --live
bash ~/configs/linux/noctalia/profile.sh status
```

Live switching updates generated files, validates candidate configurations and
uses the native Umbriel and Noctalia reload, palette and wallpaper IPC commands.
New Foot windows use the rendered theme. Existing managed Foot windows receive
OSC foreground/background/alpha, cursor, selection and 16 ANSI color updates
through their own PTYs. Font, padding and other terminal geometry apply to new
windows only. Applications with their own explicit RGB colors retain those colors.
No daemon, extra package, sudo or terminal restart is necessary. To refresh the
current theme without switching, use `bash ~/configs/linux/noctalia/profile.sh refresh-terminal`. If GUI appearance overrides conflict, live switching refuses
rather than racing the shell's settings writer. Queue a switch instead:

```bash
bash ~/configs/linux/noctalia/profile.sh select pantheon
```

The queued theme is applied when you next log in, before launching either
component, and backs up settings before replacing only the theme-owned
appearance fields. Other settings and data are retained; known capsule group
style fields are updated without deleting group membership. On failure the
previous configuration remains available (when the output connector is unchanged).
The default theme picker tries live and queues when GUI appearance overrides
prevent it. The optional `--palette wallpaper` mode is also supported by select.
Greeter appearance remains the installed declarative theme; automatic privileged
greeter sync and native visual theme editing are not implemented yet.

Recovery: from a fresh TTY, run `bash ~/configs/linux/noctalia/fresh.sh --disposable --theme f40`.
For permanent fallback, rename the profile directory only after logging out.
The direct session fallback stays independent from the persistent profile.

Host tests cover generation, preserved GUI override values and capsule members,
queued theme application, and mocked native IPC. Live reload, settings
persistence across real login and existing app rendering require VM acceptance.

### Native graphical theme picker

In the running persistent desktop, install the local Noctalia v5 panel:

```bash
cd ~/configs
git pull --ff-only
bash linux/noctalia/profile.sh install-picker
```

Super+T now enters an Umbriel submap that shows a native transparent Noctalia layer with a centered carousel with only the wallpaper, theme
name and accent dot overlaid in the image’s lower-left corner. Left/Right (including held keys) slide the enlarged centre
preview; click a side preview to centre it, or press Enter/click the centre to
apply. The strip wraps around; the centred theme previews its wallpaper,
Noctalia palette and the colours of existing managed Foot windows. Escape or
closing the panel restores the original appearance, while Enter commits the
full validated theme (including its geometry). The preview never changes the
profile marker or generated compositor/terminal config. The picker no longer uses a floating panel, so it has no Noctalia glass
backing at all. A lightweight Noctalia service subscribes to native Umbriel
submap events (no external process or polling); entering the submap shows the
transparent layer, leaving it hides the layer. Escape and Super+T reset the
submap directly even if picker IPC is unavailable. Native image/row controls
do not expose wheel or drag navigation in Noctalia 5.8.0; those Impasto gestures
are not implemented. Apply uses the
same resolver and live IPC transaction as the terminal picker. If theme-owned
GUI appearance overrides conflict, the selected theme is queued for next
login; unrelated failures are reported rather than silently queued. The plugin
is loaded from the isolated profile data directory, uses no new packages or
background daemon, and does not change the greeter. The installer verifies the
native enabled registry and validates the new binding, rolls back installed
files and binding if activation/reload fails, and can be rerun to update the
plugin. Plugin enable is an app-managed setting; if activation fails after
enabling, it may remain listed as enabled until disabled or reinstalled.
The terminal fallback remains available:

```bash
bash ~/configs/linux/noctalia/profile.sh choose
```

Host tests verify catalog, binding persistence, conflict handling and rollback;
the panel's actual visual layout and IPC require VM verification.

Preview recovery: a short-lived transaction record remembers the applied
scheme/wallpaper and original theme-owned override values. Serialized,
token-scoped preview requests cannot overwrite a newer selection after
dismissal. On graceful close the native IPC restores the original appearance;
if the shell crashes or the VM is restarted mid-preview, the next persistent
login restores only the override fields changed by preview before launching
Noctalia. To cancel manually from the running persistent desktop:

```bash
bash ~/configs/linux/noctalia/profile.sh cancel-preview
```

Preview starts immediately when the selection changes (latest selection wins
while an IPC request is in flight). The carousel settles faster and has no
stock panel open/close animation. Native theme palette transition timing is
still controlled by Noctalia’s global animation settings, which remain unchanged.
Preview uses palette and wallpaper IPC and Foot OSC only. Geometry and other
theme-specific settings are applied on explicit selection, not while browsing.

If the overlay fails to appear, Escape resets the picker submap without
relying on Noctalia. You can also run `umbriel msg submap reset` from a terminal.
The overlay only exists while the submap is active.

### Native split bar

The saved Impasto grouped layout is approximated with three native Noctalia
capsule groups: launcher/tray/workspaces, clock/date plus active privacy/media,
and notifications/system controls. The bar's background is transparent and
its whole-bar compositor blur is disabled to preserve the gaps. Capsule
appearance follows the selected profile. The native control center opens as
a centered floating panel to avoid inheriting the transparent bar backing.
The original content-fitted morphing notch and all of its transient modules
are not yet reproduced by native capsules.

Update the running persistent profile without changing themes or compositor
keybindings:

```bash
bash ~/configs/linux/noctalia/profile.sh refresh-panel
```

The refresh validates rendered files and rolls back on reload failure. It
refuses to overwrite GUI bar overrides.
