# Arch desktop

## First login setup

Start with a bootable Arch installation, a regular account, graphics drivers, a working user bus, networking and a way to start Mango. Review `packages/desktop.txt` for the tools used by the configuration and checks. Package availability depends on the repositories configured on the machine. The VM uses CachyOS packages. The native, foreign (aur) and versioned installed lists are inventory snapshots produced by `pkg-save`. Do not replay them as installation instructions.

Run `./check.sh` from this directory to deploy into a temporary home, compile the engine with strict warnings, parse QML and Zsh, render all five templates for each palette and check Mango, Foot and JSON output. This uses the installed packages and does not start a desktop.

On an empty account with the dependencies installed, run `./bootstrap.sh` as that user before starting Mango. It checks dependencies, deploys Chezmoi sources, builds the engine and applies Pantheon. A compositor reload warning is expected before login. Subsequent runs use a marker under the user's state directory and preserve the selected theme. First installation refuses conflicting files. Use the default ~/.config location for now. The script does not set the login shell, configure services or repositories, install packages or alter boot settings.

The existing VM predates the bootstrap marker. Use targeted Chezmoi updates there. The parent checkout's .chezmoiroot selects linux/chezmoi. For a standalone checkout pass `--source "$PWD/chezmoi"` to Chezmoi.

## Configuration and recovery

- Change shortcuts and layout in `chezmoi/dot_config/mango/config.conf`. Validate with `mango -p -c "$PWD/chezmoi/dot_config/mango/config.conf"`. Apply only the edited targets. Super+R reloads Mango. Tap Super or press Alt+Space for applications. Ctrl+1–9 switches tags and Alt+1–9 moves the focused window.
- Change fonts, spacing and effects in `themes/style.toml` under dot_config. Each theme owns its palette and wallpaper. The thumbnail list is currently explicit in Quickshell. Deploy the changed sources and run `theme reload` in Mango. Use `theme apply pantheon` to return to the default.
- Keep a copy of known-good source files before edits. Restore those sources and reapply the same targets to roll back. Verify Quickshell reloaded the complete change with `quickshell log --tail 15 --no-color` and check both mmsg watchers. The VM loaded only the first component change during one multi-file apply.
- The engine generates mango/theme.conf, foot/theme.ini, starship.toml, hypr/hyprlock.conf, themes/active.json and themes/current. Mango reloads on apply. Quickshell watches active.json. Foot receives live palette updates, with font and geometry changes on new windows. Starship reads settings at the next prompt. Hyprlock uses the next launch. GTK, Qt application chrome, browser and editor adapters remain outstanding.

## Desktop interactions

| Shortcut | Action |
| --- | --- |
| Super alone or Alt+Space | Search desktop entries by name, ID, generic name, keywords or description |
| Up, Down, Page Up, Page Down | Move the launcher selection |
| Enter or Escape | Launch the selection or close the menu |
| Super+Ctrl+S | Open system controls |
| Super+Ctrl+N | Open notifications and mark them read |
| Super+Ctrl+T | Open on the active theme. Arrow keys cycle, Enter applies and Escape cancels. |
| Tab, Shift+Tab and Space | Focus and activate menu buttons |
| Volume keys | Change output by 5 percentage points or toggle mute |

Edit the bindings in `chezmoi/dot_config/mango/config.conf`. Mouse-opened menus use the clicked screen. On multiple displays keyboard shortcuts request the pointer location from Mango. The launcher is centred and the other menus align with the right edge.

SystemControls.qml loads when the menu opens. Use the slider, mouse wheel or buttons for audio. The network and Bluetooth controls depend on NetworkManager and BlueZ. The VM has Ethernet only. Wi-Fi and Bluetooth toggles appear when adapters are available. Disconnecting active Wi-Fi asks for confirmation. Network selection and device pairing are outside this menu.

NotificationHistory.qml keeps up to 30 entries in memory. Actions are available while the sender's notification is live. Expired transient notifications disappear. Normal expired messages remain until dismissed, cleared or evicted. The centre does not show pop-up banners. The count indicates unread messages.

Set `effects.lock_blur_passes` in themes/style.toml to 2 to restore the previous lock blur, then deploy the file and run `theme reload`. This is independent of Mango blur. Lock startup and authentication require a separate approved console test.

## VM audit and priorities — 15 December 2026

KVM, 1280×800 Virtual-1, Mango 0.19.15, Quickshell 0.3.2, Qt 6.12.1, Foot 1.28.0, Hyprlock 0.9.8. NetworkManager connected, PipeWire and WirePlumber running, Bluetooth inactive. CUPS, SSH, firewalld, SDDM and desktop portals running. Root storage used 5.9 GiB of 63 GiB. Package inventory matched pacman. Initial Chezmoi status was clean. The Linux tree and parent .chezmoiroot were untracked.

1. Monitor Quickshell compatibility after Qt upgrades. Check portal registration warning. Keep Suspend absent until console recovery and SSH persistence are proven. Test lock latency only with approval and console recovery available. Hyprlock uses immediate rendering without fade. The wallpaper stays in place. The default lock blur is zero passes.
2. Verify physical shortcut forwarding, mouse chords, narrow layouts and multiple monitors. Test Wi-Fi and Bluetooth controls on suitable hardware. Avoid disconnecting SSH. Review the Nano editor default once a VM-side editor is chosen.
3. Measure frame latency, sustained idle use, GPU and fullscreen performance under controlled conditions. Quickshell PSS snapshots went from 416234 to 410772 KiB, excluding the two new mmsg watchers. The two-second process launch timer is gone. These samples cannot establish a net saving. Compare cold sessions before drawing conclusions.
4. Test the bootstrap on clean Arch, including repository availability, session startup, optional Bluetooth and audio routing. Test GTK and Qt adapters against installed applications. Keep independent editor settings separate. Physical deployment remains a separate decision.

## Quickshell compatibility

The packaged Quickshell 0.3.2 was built with Qt 6.12.0. This VM runs a local 0.3.2 rebuild against Qt 6.12.1. Mango starts ~/.local/bin/quickshell explicitly because its login PATH omits ~/.local/bin. The launcher prefers /usr/bin/quickshell when compatible, falling back only to a matching local build of this release. The qs symlink uses the same launcher. Short-lived Mango IPC calls can still use the packaged CLI.

Check with `~/.local/bin/qs -Vv` and `~/.local/bin/qs --private-check-compat`. The compatibility flag is an internal interface in 0.3.2. Recheck it on upgrades. If both copies mismatch, the launcher uses the packaged executable and leaves the warning visible. With the optional build dependencies listed in `rebuild-quickshell.sh` installed, run that script as the desktop user to regenerate the local executable. It does not restart anything. Changes take effect at the next shell start. The binary belongs outside Git. Once the packaged copy matches, the local executable can be retired.
