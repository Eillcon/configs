# Noctalia v5 trial — phase 0
Decision: evaluate native Noctalia v5.8 on existing Hyprland VM, without switching the selected compositor, installer, app role manifest, or existing shell on main. Source: old_configs experimental/plugin-approach acd2ac735e31db34f9303690c33cab353586798c, especially linux/desktop/noctalia/config.toml. Current appearance resolver remains authoritative. The exact morphing island and refraction are not implemented in this trial.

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

## Clean Arch-family VM (no previously installed desktop)

From the normal user's local TTY, no existing compositor required:
```sh
sudo pacman -Syu --needed git python
git clone --branch experimental/noctalia https://github.com/Eillcon/configs.git ~/configs
cd ~/configs
bash linux/noctalia/fresh.sh --install
bash linux/noctalia/fresh.sh --theme f40
```

The install action reads the isolated trial package set in the central package manifest; it performs a regular full package upgrade, but does not invoke the production installer, install Quickshell, change the selected kernel/bootloader/login manager, or enable system services. This assumes a working network and sudo. The launch action generates a disposable Hyprland configuration and Noctalia profile with native wallpaper ownership, matching the existing theme source. Super+Return opens Foot; Super+Space launcher; Super+comma settings; Super+N notifications; Super+1…0 selects ten workspaces; Alt+Q closes a window; Super+Shift+E exits to the TTY. These are temporary preview bindings, not a replacement for the approved full keymap. No native lock or suspend test yet. On a VM without NetworkManager/BlueZ active, corresponding widgets will lack device data; don't change the existing network backend solely for preview. Relaunch with --theme iss or --theme pantheon for contrast. Do not use this as permanent daily login; it will regenerate private config on each run. If installed versions differ or validation fails, stop and send the error.
