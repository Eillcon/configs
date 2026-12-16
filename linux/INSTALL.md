# Install and validate the v0.1 Arch desktop

Use a clean Arch installation and a regular account. Keep your working CachyOS installation, its boot entry and an independent backup while testing. The project manages user configuration only. Disk layout, encryption, bootloader, firmware, networking and drivers remain part of the machine setup. See the [Arch installation guide](https://wiki.archlinux.org/title/Installation_guide).

## 1. Prepare stock Arch

- Boot the base installation and confirm you can log in on a TTY as your regular user and access a working network. Keep the live USB available.
- Install Git if the base installation has no Git. Use the stock Arch repositories and a full system upgrade. The project has no CachyOS repository requirement. The manifests called `installed.txt`, `native.txt` and `aur.txt` describe the development VM.
- Clone the private repository to `~/Projects/configs` using an SSH key configured on this machine. Select the exact Git revision you intend to test. Record `git rev-parse HEAD` and, after installing the packages, `pacman -Q` for the trial. Arch is rolling release and the manifest names packages without pinning their versions.

From the Arch trial installation:

```sh
mkdir -p "$HOME/Projects"
git clone git@github.com:Eillcon/configs.git "$HOME/Projects/configs"
cd "$HOME/Projects/configs/linux"
git switch experimental/full-desktop
# For repeatable trials, record the revision and use git switch --detach REVISION on a separate trial checkout.
git rev-parse HEAD
xargs -ra packages/desktop.txt sudo pacman -Syu --needed
```

This installs only the required desktop packages. `bootstrap.sh` checks this manifest but does not install packages. Install optional applications independently, for example by running `../zed/install.sh` or following [Brave's module](../brave/README.md). Neither application is required for bootstrap or desktop validation. To install the selected everyday apps together, run `../default-apps/install.sh`.

Use NetworkManager on the trial if it owns networking. Enable `NetworkManager.service` for boot and connect with `nmtui` locally. Avoid running multiple network managers on the same device. A normal PAM login provides the user service manager and session bus. PipeWire, WirePlumber and the PulseAudio-compatible socket should be available in that session. Check them with `systemctl --user status pipewire.socket pipewire-pulse.socket wireplumber.service`.

The existing file-picker and screen-sharing integration uses `xdg-desktop-portal-gtk` and `xdg-desktop-portal-wlr`. The GTK portal and GSettings schema are required for the dark preference; install the WLR portal when screen sharing is needed, then test those applications. The packaged Mango supplies the session entry and portal preferences. The manifest includes `bluez`, `bluez-utils`, `wlr-randr`, Python and XWayland. Enable `bluetooth.service` on the physical machine (`sudo systemctl enable --now bluetooth.service`) if Bluetooth is wanted. Pair a real device with `bluetoothctl` and verify reconnect and the Quickshell controls. Open Display settings from the launcher or System controls. Test the reported modes, scaling and arrangement. Apply starts a 15-second reversible trial; Keep changes saves the confirmed layout for this machine. The detached rollback process exits after each trial. Wdisplays is no longer part of the required manifest. Validate the replacement before removing an existing installation. Keep application installations and their independent configuration separate.

## 2. NVIDIA on the physical trial

For the RTX 4060 Ti, use the Arch NVIDIA packages for the kernel you boot. For example, stock `linux` uses `nvidia-open` with `nvidia-utils`. `linux-lts` has `nvidia-open-lts`. For a custom kernel use the corresponding headers with `nvidia-open-dkms`. Install the driver and its userspace in the same full upgrade. When testing 32-bit games, use the matching `lib32-nvidia-utils` from Arch's multilib repository. See [Arch NVIDIA guidance](https://wiki.archlinux.org/title/NVIDIA) and the [nvidia-open package](https://archlinux.org/packages/extra/x86_64/nvidia-open/).

From a TTY after booting the trial, check `nvidia-smi` and `cat /sys/module/nvidia_drm/parameters/modeset`. Confirm that the driver sees the card and DRM modesetting reports `Y` before trying Wayland. Keep GPU-specific settings out of the portable Mango configuration until a measured hardware test calls for them. If login or rendering fails, return to the TTY or boot CachyOS. Record logs before changing driver or kernel flags.

## 3. Bootstrap and start the desktop

Run as the new regular user from `~/Projects/configs/linux`, before starting Mango:

```sh
./bootstrap.sh
./check.sh --all
```

Bootstrap checks the manifest, validates the config, applies Chezmoi, builds the theme engine and generates the first theme offline. It then links compatible static desktop files to the checkout. Theme inputs, generated outputs and runtime state remain real files. It refuses to take over conflicting files on a first run. Reruns preserve the selected theme. It leaves package management, services and the login shell alone. Use the default `~/.config` on this release.

For later targeted Chezmoi commands, set `sourceDir` in the user's `~/.config/chezmoi/chezmoi.toml` to the absolute path of the **repository root**, for example `sourceDir = "/home/eillcon/Projects/configs"`. Keep other existing settings in that file. The repo's `.chezmoiroot` selects `linux/chezmoi`. Verify the result with `chezmoi source-path`. Do not use an unqualified `chezmoi apply` or global symlink mode: it would undo selected links or break theme safety. Use `./link-configs.sh` for existing VM conversion and static link repair; deploy copied theme files with targeted `chezmoi --mode file apply` commands. Edit the checkout, not generated files.

Choose **Mango** on a display manager you already use, or start it with `mango` from a local, logged-in TTY. Mango sets the GSettings dark preference and starts the Quickshell wrapper. GTK settings are deployed for GTK3 and GTK4. Check `gsettings get org.gnome.desktop.interface color-scheme` in the logged-in session; it should return `'prefer-dark'`. Apps may need reopening and can override the preference. Foot, workspace switching, the lock binding and Mango exit are direct bindings. A matching Qt build is important. From a normal session test `~/.local/bin/quickshell --private-check-compat` and read the startup log. If it reports a mismatch after a full upgrade, see the [Quickshell compatibility notes](README.md#quickshell-compatibility). Keep a recovery login available when trying a rebuilt shell.

## 4. Recovery and acceptance

- **Recover from the TTY.** If the shell fails, TTY and terminal access take priority. Exit Mango cleanly with **Super+Ctrl+Shift+Q** when available. From the local TTY, `mango -c "$HOME/.config/mango/rescue.conf"` starts a minimal session with no shell or theme include. Use **Alt+Enter** for Foot with stock settings, **Ctrl+1–4** for workspaces and **Super+M** to exit. If Mango itself fails, stay in the TTY or boot the preserved CachyOS installation.
- **Restore static files.** Use `./bootstrap.sh restore .config/quickshell` or a specific file from the checkout you trust. Review the diff, then confirm to back up and reapply it. Use `theme reload` inside Mango to regenerate appearance. To regenerate without a live session, run `THEME_OFFLINE=1 ~/.local/bin/theme reload`.
- **Prove the daily loop.** Test cold and repeat login, Super+Enter, Alt+Space fallback launcher, Super tap on the actual keyboard, workspace switching and moving windows, close and exit, clipboard and file pickers in work apps, audio and mic, network and displays. Verify the fallback is reachable and that **Super+L** locks and accepts your password in an approved local console test. Sleep is disabled and remains a separate hardware test.
- **Prove the hardware loop.** Verify the expected refresh rate on the 180 Hz output, hotplug, scaling, monitor arrangement, native Wayland and XWayland apps, fullscreen, Vulkan and one actual game. Measure idle CPU/PSS and frame pacing at comparable settings. If blur or animations cause trouble, set `effects.blur = false` or `animations.enabled = false` in `style.toml`, deploy the style file and reload the theme. Enable optional features one at a time after a stable baseline.

Consider replacing CachyOS only after a clean Arch trial passes the essentials and a restore from the independent backup has been demonstrated. The VM does not establish physical display, lock recovery, suspend or gaming readiness.

For a read-only hardware, package and resource snapshot, run `./audit-hardware.sh` on CachyOS and the new installation from their local graphical sessions. Close applications and leave menus closed for the sample. VM results do not establish physical GPU or Bluetooth readiness. See [gaming setup](../gaming/README.md) for the optional CachyOS gaming profile.

## 5. Manual v0.1 release checks

1. **Cold boot and graphical login.** Reboot the trial, select Mango in the display manager, or log in on a TTY and start `mango`. Expected: the desktop, wallpaper and panel appear; `Super+Enter` opens Foot. Diagnose with `journalctl -b --no-pager -p warning`, `pgrep -a 'mango|quickshell'` and `quickshell log --tail 100 --no-color`.
2. **Lock and unlock.** From Mango press **Super+L**, wait for the lock screen, then enter the account password. Expected: the screen locks and returns to the same session only after successful authentication. Diagnose with `pgrep -a hyprlock` and `journalctl -b --no-pager | grep -Ei 'hyprlock|pam|lock'`. Keep the TTY or another recovery route available during this check.
3. **TTY recovery.** Switch to a local TTY with **Ctrl+Alt+F3**, log in, and run `mango -c "$HOME/.config/mango/rescue.conf"`. Expected: a minimal session starts without Quickshell or a generated theme; **Alt+Enter** opens Foot, **Ctrl+1–4** changes workspaces, and **Super+M** exits. Diagnose startup errors in the TTY output and with `journalctl -b --no-pager | grep -Ei 'mango|drm|wayland'`.
4. **Fresh-login memory.** After a reboot, log into Mango and leave menus and applications closed for one minute. Run `ps -C mango,quickshell -o pid,rss,cmd` and, for each listed PID, `awk '/^(Name|Pid|Pss|Rss):/{print}' /proc/PID/smaps_rollup` (replace `PID`). Expected: the processes remain present and memory is stable across repeated samples; record RSS and PSS without applying a VM-derived threshold. Diagnose growth with `quickshell log --tail 100 --no-color`, `journalctl -b --user --no-pager` and `cat /proc/PID/status`.
5. **Clean Arch reproducibility.** On a separate stock Arch installation, follow sections 1–3 exactly and record `git rev-parse HEAD`, `pacman -Q`, and the output of `./check.sh --all`. Expected: packages resolve from stock repositories, bootstrap completes for a new account, and all checks pass. Diagnose package resolution with `pacman -Si PACKAGE`, deployment conflicts with `chezmoi diff`, and runtime startup with the commands in step 1. Keep this clean installation separate from the working OS until the trial passes.

## 6. External personal-file backup and restore drill

From the working system, use `backup-personal.sh` with a destination on an
independently mounted drive and explicitly chosen HOME-relative files or
directories. The destination must already exist outside HOME. It never
deletes source files, automatically selects private files, or overwrites a
previous archive. Close applications modifying the selected files first.

```sh
./backup-personal.sh create /run/media/"$USER"/BACKUP Documents Projects
# Use the actual printed backup directory:
./backup-personal.sh verify /run/media/"$USER"/BACKUP/personal-XXXXXXXX
```

Check that the destination is actually on a separate physical device (for
example with `findmnt -T DESTINATION` and `lsblk`). An archive on another
partition of the same disk is not an independent backup. Large games or
selected application data can be included explicitly; a tar archive is
unencrypted and can contain secrets if you include them. Keep it private.
Use `tar -tf ARCHIVE` to review the archive and extract selected files into
a new empty test directory, not over HOME. Open and compare representative
files before treating the backup as usable. Archive verification checks the
checksum and archive readability, not that every wanted file was selected.
The existing configuration export and Btrfs snapshots remain separate.

For authentication failures, check the actual local keyboard layout and
Caps Lock, then use a separate TTY login to distinguish the account password
from the graphical lock path. Inspect the local PAM/Hyprlock logs; do not
disable PAM, authentication or faillock. The current keymap uses
Super+L. Keep a TTY or preserved OS available during an approved test.

## 7. Gaming modifier trial

Use the existing preferences JSON editor to set `gamingMatch` to exact observed game app IDs from `mmsg get all-clients` (do not guess Steam/Proton window IDs). Add a `Gaming` object to `modifiers` with the desired supported effects, such as `{"name":"Gaming","effects":{"dnd":true,"activitiesVisible":false}}`. The automatic modifier applies only while a matching window exists; manual gaming activation is independent. Verify restoration on game exit. Global optional GameMode and MangoHud launch wrappers use the `gaming.gamemode` and `gaming.mangohud` booleans in desktop.json (both disabled by default). These are launcher wrappers, not guaranteed injection into Steam or an already-running game; use native provider settings where needed. Instant replay and per-game editors are removed. Manual recording remains opt-in.

## 8. Source-level configuration rollback

From the TTY or SSH, first review and preserve working-tree changes. Linked
static files follow the checkout immediately. Log out of Mango before restoring
shell files, and keep the fallback session available.

```sh
./config-recovery.sh preview KNOWN_GOOD_COMMIT chezmoi/dot_config/quickshell
./config-recovery.sh restore KNOWN_GOOD_COMMIT chezmoi/dot_config/quickshell
./check.sh --all
./bootstrap.sh
```

The helper refuses a dirty selected scope, traversal, file additions/removals
and type changes. Select a narrower path when a revision differs structurally;
review structural changes using Git separately. It only modifies selected
tracked working-tree files after confirmation, not HEAD, the index, other
modules or the remote. Review and commit the resulting source changes yourself.
For copied managed files, bootstrap's explicit restore workflow is still
available; generated theme output is rebuilt from the restored source.
This is not Btrfs root/bootloader rollback.

## Approved keymap

See [KEYMAP.md](KEYMAP.md). Normal-session recovery is Super+Ctrl+Shift+Q to exit and Super+Ctrl+R to reload. The independent rescue session retains its original shortcuts. Log out before pulling linked QML/config changes. Test every new binding from a recovery-capable VM; optional Brave/Yazi and screenshot/recording tools must be installed separately.
