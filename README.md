# Personal desktop configuration

This branch is a scaffold for reproducing the selected Hyprland/Quickshell desktop on an existing Arch installation. It is not an operating system installer or a runnable desktop yet.

## Package ownership

- `linux/packages.txt`: explicitly selected shared desktop/feature packages; pacman resolves mandatory transitive dependencies.
- `defaults.toml`: active app roles and additional applications.
- `apps/<name>/module.toml`: the application's command, native Arch packages and AUR packages.
- `hardware/<profile>/packages.txt`: machine-specific GPU packages; the kernel and its matching driver module must be selected for the actual machine.

Package text files use one package per line; blank lines and lines beginning with `#` are ignored. Desktop entries prefixed with `aur:` must use a separately reviewed AUR installation route. TOML modules keep native and AUR packages in separate arrays. The future installer should deduplicate native packages from all selected manifests, enable multilib for the selected gaming modules and keep AUR installations separate. Do not install all optional packages mentioned in comments.

No automatic package removal, kernel replacement, bootloader modification, or driver selection is implemented. Services and QML, Lua and theme implementations remain pending. Foot has a base configuration for testing deployment.

## Device profiles

Each directory under `hardware/` names a profile. Desktop and laptop currently inherit all shared apps. The VM profile excludes Steam, Lutris and GameMode and requests no physical GPU drivers. The resolver and sync command implement the following rules. Package installation remains a later stage.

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

Appearance ownership: `linux/appearance/style.json` is intended for shared visual settings; `themes/*.json` for named palettes; a generated `active.json` outside Git for the active appearance. Application theme templates consume the active appearance. Quickshell settings should own feature preferences rather than duplicate shared appearance values. The exact schema and deployment implementation remain to be completed.

Review QML and Python placeholders against retained functionality before implementing them. Prefer native Quickshell APIs and existing utilities over custom persistent processes. Do not remove features solely to reduce file counts. Verify Hyprland configuration syntax against the installed version, import actual wallpaper assets and preserve upstream licence notices when copying code.


## Stage 1: manifest validation

Requires Python 3.11+ (standard library only). Run `python3 tools/resolve.py --profile desktop` or `--profile laptop` for the effective JSON plan, `--all` for all profiles, and `./check.sh` for validation and unit tests. These commands are read-only with respect to system configuration. Manifest validation checks the declared plan. Package availability and GPU compatibility remain unverified.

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
profile. Subsequent calls can omit --profile. To apply later changes, update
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
selected terminal preferences. No graphical session is started by sync.

The check script validates all profiles and runs the resolver and deployment
tests. Deployment tests require real Chezmoi and a non-root user, and report
skips when either prerequisite is absent. They use disposable home directories.
