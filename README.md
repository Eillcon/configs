# Personal desktop configuration

This branch reproduces a personal Hyprland/Quickshell desktop on an existing Arch installation. The compositor, terminal environment and shared appearance are implemented; the desktop shell is still being built. It is not an operating system installer.

## Package ownership

- `linux/packages.txt`: explicitly selected shared desktop/feature packages; pacman resolves mandatory transitive dependencies.
- `defaults.toml`: active app roles and additional applications.
- `apps/<name>/module.toml`: the application's command, native Arch packages and AUR packages.
- `hardware/<profile>/packages.txt`: machine-specific GPU packages; the kernel and its matching driver module must be selected for the actual machine.

Package text files use one package per line; blank lines and lines beginning with `#` are ignored. Desktop entries prefixed with `aur:` must use a separately reviewed AUR installation route. TOML modules keep native and AUR packages in separate arrays. The installer deduplicates native packages, checks multilib requirements and keeps AUR builds separate. Do not install all optional packages mentioned in comments.

Package installation requests no automatic package removals, kernel replacements or bootloader modifications. The installer selects graphics drivers using hardware and kernel checks. Hyprland and Foot use the shared appearance. Quickshell services are being added in stages.

## Device profiles

Each directory under `hardware/` names a profile. Desktop and laptop currently inherit all shared apps. The VM profile excludes Steam, Lutris and GameMode and declares Mesa with a software Vulkan fallback. The resolver and sync command implement the following rules. Package installation uses the same resolved profile.

1. On first install, choose a profile explicitly. Save its name in local Chezmoi data outside Git. Reuse it on sync and stop if the profile is missing or unknown.
2. Start with `defaults.toml`. Replace only the role keys specified in the selected `profile.toml`. Apply exclusions to the additional apps, then merge additions. Reject conflicting lists and unknown modules. Always include the resolved role apps.
3. Combine the selected app packages with `linux/packages.txt` and only this profile's `packages.txt`. Excluding an app skips its deployment and does not uninstall it.
4. Use shared Hyprland monitor settings unless the profile supplies a non-empty `monitors.lua`, which replaces the shared monitor file.

For example, setting `exclude = ["steam", "lutris", "gamemode"]` in the laptop profile would skip those additional apps there. This example is inactive.

## Dependency rationale

The personal QML interface uses Quickshell, which uses Qt and communicates with Hyprland and system services. SDDM independently uses Qt. Hyprland and Qt both rely on the system graphics stack and Wayland. Shared services include PipeWire/WirePlumber, NetworkManager, BlueZ, UPower, Polkit and systemd. The desktop configuration declares tools it actually needs, not every library pulled in by packages. Steam and Lutris retain Python as a package dependency even if custom Python helpers are later replaced.

The selected icon and cursor packages match the saved desktop snapshot. The chosen recorder is wf-recorder provisionally; test recording on both hardware profiles before finalising. Theme tools, preview tooling, optional helpers and the final package set must be verified against the implemented retained feature dependency closure.

Source baseline: experimental/plugin-approach at acd2ac735e31db34f9303690c33cab353586798c (snapshot/packages and snapshot/home/.config).

## Configuration ownership and deployment

Chezmoi is the selected deployment mechanism. `.chezmoiroot` selects `chezmoi/` as the source root. Keep canonical desktop configuration in `linux/`, application configuration directly in `apps/<name>/`, and machine overrides in `hardware/<profile>/`. Keep shared application selection in `defaults.toml`. Chezmoi target templates will reference canonical sources rather than duplicate them; only selected applications and the chosen hardware profile should be deployed. `sync.sh` previews or explicitly applies the current checkout using the local device profile. Do not deploy empty placeholders.

Appearance ownership: `linux/appearance/style.json` is intended for shared visual settings; `themes/*.json` for named palettes; a generated `active.json` outside Git for the active appearance. Application theme templates consume the active appearance. Quickshell settings should own feature preferences rather than duplicate shared appearance values. The generated versioned appearance is deployed at ~/.config/personal-desktop/appearance/active.json; consumers read its colors and style objects. The selected theme and palette mode are remembered with the local device profile.

Review QML and Python placeholders against retained functionality before implementing them. Prefer native Quickshell APIs and existing utilities over custom persistent processes. Do not remove features solely to reduce file counts. Verify Hyprland configuration syntax against the installed version, import actual wallpaper assets and preserve upstream licence notices when copying code.


## Stage 1: manifest validation

Requires Python 3.11+ (standard library only). Run `python3 tools/resolve.py --profile desktop` or `--profile laptop` for the effective JSON plan, `--all` for all profiles, and `./check.sh` for validation and unit tests. These commands are read-only with respect to system configuration. Manifest validation checks the declared plan. Package availability and GPU compatibility are checked separately during package planning and installation.

## Stage 2: Chezmoi deployment

Install Python 3.11+ and Chezmoi before running these commands. Use a fresh VM
or a disposable home for first testing. Keep the source checkout on the
selected branch. No packages or system services are installed by sync.

```sh
./sync.sh --profile vm --dry-run
./sync.sh --profile vm --apply
./sync.sh --verify
./sync.sh
./check.sh
```

Use desktop or laptop instead of vm on the corresponding device. The default
action is to show a diff. Only --apply writes managed files and saves the
profile and appearance selections. Subsequent calls can omit --profile. To apply later changes, update
the Git checkout and run ./sync.sh --apply. Sync does not fetch or pull Git.

The wrapper remembers the profile in
`$XDG_CONFIG_HOME/chezmoi/personal-desktop.json` (default
`~/.config/chezmoi/personal-desktop.json`). It resolves manifests anew on each
run and passes the effective plan to Chezmoi using a temporary JSON config.
Chezmoi uses a dedicated persistent state under
`$XDG_STATE_HOME/personal-desktop/` (default `~/.local/state/`). Preview and
verification use temporary state. Use the wrapper so the plan is supplied;
direct Chezmoi commands without it are unsupported. Managed targets currently
use the standard Arch home location `~/.config`.

Foot is deployed to `~/.config/foot/foot.ini` only if selected and non-empty.
A non-empty resolved monitor file is deployed to
`~/.config/hypr/monitors.lua`; the empty monitor placeholders are ignored.
Inactive or empty targets are skipped, so existing user files are retained.
Foot's theme adapter and other application targets will be enabled when their
configurations are implemented. The font and padding match the previously
selected terminal preferences. Sync does not start a graphical session; from an existing Hyprland session it refreshes the current theme.

The check script validates all profiles and runs the resolver and deployment
tests. Deployment tests require real Chezmoi and a non-root user, and report
skips when either prerequisite is absent. They use disposable home directories.

## Stage 3: package installation

Run from an existing x86_64 Arch or CachyOS installation as your regular user,
with Python 3.11+, Git and sudo available. Check [Arch News](https://archlinux.org/news/)
before applying a system upgrade.

```sh
./install.sh --profile vm --dry-run
./install.sh --profile vm --apply
./install.sh --verify
./sync.sh --verify
```

The default action previews missing native and AUR packages without changing
the machine. Apply installs missing packages, verifies them and deploys the
currently implemented Chezmoi targets. The resolved profile is saved by
successful deployment. Use --packages-only to install and verify without
deploying or changing the saved profile. Subsequent calls can omit --profile
when a profile has been saved. Neither install nor sync updates the Git checkout.

Native packages use a full Pacman upgrade transaction with --needed whenever
packages or AUR builds are required. Pacman continues to resolve transitive
dependencies and prompt for its transaction. Already-installed packages are
not reinstalled. A full system upgrade can update the current kernel; the
installer does not explicitly replace the selected kernel or edit its bootloader.

For desktop or laptop use --profile desktop or --profile laptop. If gaming or
other selected packages require multilib, the preview reports its status.
With --apply --enable-multilib, the installer can uncomment the exact standard
Arch stanza in /etc/pacman.conf after checking the candidate and preserving a
numbered backup. For a custom stanza, enable the correct repository manually.

AUR packages are cloned from their package-base repositories into a temporary
directory as the current user. Review all PKGBUILD and accompanying files in
the printed directory before confirming each build. Builds run with makepkg
and Pacman installs their dependencies. Base-devel is installed when AUR
packages need building. Alternatively, explicitly choose an existing helper
with --aur-helper paru or --aur-helper yay. No AUR helper is auto-installed.
The current AUR packages have matching package and package-base names. A new
split AUR package or AUR-only build dependency may need an existing helper.
If a build fails, the installer stops before deploying configuration; retrying
rechecks installed packages and starts from the missing ones.

Graphics selection:

- VM: Mesa and software Vulkan, without physical GPU driver selection.
- Intel/AMD PCI graphics: select matching Mesa Vulkan packages and 32-bit
  equivalents if multilib is required. Real GPU support still needs testing.
- RTX 4060 Ti: validate the detected NVIDIA PCI device IDs. Stock Arch kernels
  receive their matching open module packages. Existing compatible custom
  kernel modules are preserved; when DKMS is required, matching headers are
  included for known kernels or required to be declared for other kernels.
  After installing, verify the module version against the installed NVIDIA
  userspace version for each detected installed kernel.
- Other NVIDIA GPUs or unsupported configurations need an explicit compatible
  driver policy before installation. No legacy driver or new kernel is guessed.
  If a module check fails after an upgrade, resolve it before rebooting.

Installation does not enable services, start a graphical session, install
development runtimes through Mise or apply empty desktop placeholders. These
are later stages. The verification command checks packages and NVIDIA module
versions; it does not establish that GPU acceleration or a graphical session
works. Actual package transactions need testing in the target Arch VM.

## Stage 4: terminal environment

Run ./sync.sh to preview and ./sync.sh --apply to deploy the selected terminal configurations. Zsh is not automatically set as the login shell; run chsh -s /usr/bin/zsh explicitly if desired. Start zsh to test immediately. Foot retains its base font and padding; theme colours are deferred to stage 6. Starship uses the saved Impasto prompt layout; Zoxide and Fzf use native shell integrations, Mise activates only when selected, and y opens Yazi and returns to its final directory. No development runtimes are installed automatically. The Yazi custom file clipboard action is deferred to desktop services; built-in openers avoid requiring unselected viewers. The selected editor and terminal commands are generated from the manifest. Local overrides may be placed in ~/.zshrc.local. Existing configurations should be reviewed in the sync preview before applying.

## Stage 5: Hyprland

Targets Hyprland 0.57.2 Lua configuration. Preview and apply with sync.sh.
From a TTY run `start-hyprland`.

The saved keyboard layout is GB. The VM profile requests 1920x1080 at 60 Hz
for the Red Hat QEMU monitor; physical-device profiles continue to use their
reported preferred modes. Ten shared persistent workspaces follow the
user's previously approved configuration (0 selects workspace 10).

Native shortcuts operate independently of Quickshell:

- Super+Enter/E/B: terminal/file manager/browser.
- Alt+arrows: directional window focus; Alt+Shift+arrows: move window;
  Alt+Ctrl+arrows: resize; Alt+mouse buttons: drag/resize.
- Alt+Q or Super+Q: graceful close; Alt+Shift+Q: force-close.
- Alt+F: float/tile; Alt+Shift+F: fullscreen; Alt+M: maximise; Alt+J: flip split.
- Super+1–9/0: select workspace; Alt+1–9/0: move and follow;
  Alt+Shift+1–9/0: move without following.
- Super+Left/Right and Super+mouse wheel: bounded adjacent workspace navigation.
- Super+Z: scratchpad; Super+Shift+Z: send to scratchpad or restore.
- Alt+N / Alt+Shift+N: minimise to the hidden workspace / restore a minimised window.
- Super+Shift+Tab: cycle the focused workspace through Dwindle, Master and Scrolling.
- Super+Ctrl+Left/Right: focus monitor; Super+Alt+Left/Right: send window;
  Super+Alt+Shift+Left/Right: exchange active workspaces between monitors.
- Volume, microphone, backlight and playback keys use the selected system utilities
  (including playerctl for MPRIS controls).
- Super+Shift+D: display power; Super+Shift+E: exit.

All native and shell shortcut combinations and the supported layout order live in
`linux/shortcuts.json`. Edit that source, not deployed files. Sync validates
duplicate chords across both backends, renders `~/.config/hypr/shortcuts.lua`
and deploys `~/.config/personal-desktop/shortcuts.json` for future settings and
shortcut reference views. An empty native key disables the binding. The
first layout in the cycle is the default; cycling affects the active workspace
only and follows runtime compositor state. No shell process is required.

Shell-dependent shortcuts (Super tap, Super+Alt, Super+T, Alt+Tab overview,
Super+Tab workspace overview, etc.) share the registry but remain inactive
until the actual service or surface is implemented. Alt+Tab does not fall back
to unwanted window cycling. The native close/focus/workspace keys will gain
the recorded overlay-aware handling when those overlays exist. Removed
features' shortcuts are omitted.

Check `hyprctl configerrors`, `hyprctl monitors` and `hyprctl binds` from Foot.
The monitor profile replaces the shared automatic preferred-mode rule; the
VM override explicitly retains a preferred-mode fallback for other outputs.

## Stage 6: shared appearance

The F40, ISS and Pantheon wallpaper images and fixed colour palettes are the
saved personal assets from the snapshot identified above. F40/fixed is the
initial default to reproduce the saved appearance. The selected palette mode
and wallpaper are independent of the hardware profile and persist locally.

```sh
./sync.sh --dry-run
./sync.sh --apply
./sync.sh --verify
hyprctl configerrors
awww query

# Change the appearance (without installing packages)
./sync.sh --theme iss --palette fixed --apply
./sync.sh --theme pantheon --palette fixed --apply
./sync.sh --theme f40 --palette wallpaper --apply
./sync.sh --theme f40 --palette fixed --apply
```

`python3 linux/appearance/apply.py iss --palette fixed` is an equivalent
theme switch. `--dry-run` previews it. Omitting a selection reuses the saved
value. A regular sync after pulling does not reset the selected theme. Inspect
the generated JSON with `python3 linux/appearance/generate.py --theme iss`.
The generator alone has no deployment side effects.

- `linux/appearance/style.json`: shared fonts, padding, window/corner geometry,
  opacity, blur, animation duration, icon and cursor preferences.
- `linux/appearance/themes/*.json`: named semantic palettes. Wallpaper mode
  samples the selected bundled image using ImageMagick, builds readable dark
  surfaces and an accent, and retains semantic red/green/yellow/blue.
- `linux/appearance/wallpapers/*.webp`: original bundled images, deployed
  byte-for-byte to ~/.local/share/wallpapers.
- `~/.config/personal-desktop/appearance/active.json`: generated stable schema
  for future Quickshell components and settings. Do not edit directly.
- `~/.config/hypr/appearance.lua`: generated compositor tokens, consumed by
  look.lua, animations.lua, env.lua and autostart.lua.
- `apps/foot/theme.ini.template`, `apps/yazi/theme.toml.template` and
  `apps/zed/theme.json.template`: adapters rendered only for selected apps.
  Starship inherits the terminal ANSI colours. Open a new Foot/Yazi instance
  after switching. For Zed select *Personal Desktop* once in its theme picker;
  its existing settings are not overwritten by this stage.
- `linux/appearance/wallpaper.sh`: starts/reuses the already-selected awww
  daemon, waits for its socket and applies the image without transition.
  Hyprland calls it on session start; sync also calls it after successful apply
  in a live Hyprland session. No new persistent custom process is required.

The window gaps, rounding and borders are the previously verified stage-5
values. Terminal and future shell backgrounds use 80% opacity; compositor
window opacity remains 100% to keep text legible. Animation duration is 150 ms;
zero disables compositor animation. Graphical
theme settings, arbitrary wallpaper picker, GTK/Qt integration and lock/login
surfaces are addressed in subsequent stages. No desktop widgets or shell
process are deployed here.

Run `./check.sh` for fixed/generated palette, adapter, live-command mock,
hardware profile, and real Chezmoi disposable-home tests. Verify actual
compositor configuration, wallpaper rendering and app appearance on Arch.

## Stage 7 — Quickshell foundation

Hyprland starts the personal shell at login. The shell stays invisible until
requested. The panel and island come in Stage 8. No desktop widgets are enabled.

Chezmoi renders the selected applications, profile, shortcuts and appearance
into the Settings singleton. Edit the source manifests and run `./sync.sh --apply`
to regenerate them. Components in `linux/quickshell/components` share colours,
spacing, typography and motion through `core`. The preview loads on demand and
is discarded when closed. Its controls are demonstrations and do not change
system settings.

To test in an existing Hyprland session after syncing, run

```sh
shell_dir="$HOME/.config/quickshell/personal"
qs -n -d -p "$shell_dir"
qs ipc -p "$shell_dir" call desktop status
qs ipc -p "$shell_dir" call desktop togglePreview
```

Check both tabs, filter the application shortcuts and move the slider. Close
with the cross or repeat the toggle command. The status command reports the
active theme, profile, layout shortcut, terminal command and preview state.
