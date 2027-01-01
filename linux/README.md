# Linux desktop on CachyOS

This branch installs the personal desktop on an existing x86_64 CachyOS system.
CachyOS owns system updates, repositories, kernel, GPU drivers, bootloader,
initramfs, boot splash, filesystem layout and system optimisation. The original
personal shell and the separate `../impasto/` reference are retained.

- `selections.toml`: desktop application roles and selection.
- `packages.toml`: desktop dependencies, using the host's existing repositories.
- `../hardware/*/profile.toml`: application and monitor overrides only.
- `tools/resolve.py`: read-only plan for each hardware profile.
- `install.sh`: install missing dependencies, deploy via Chezmoi, reconcile desktop services.
- `sync.sh`: configuration-only deployment, theme and committed SDDM appearance.

## Install and update

On an existing, up-to-date CachyOS installation with Git, Python 3 and sudo:

```sh
git clone --branch impasto https://github.com/Eillcon/configs.git ~/configs
cd ~/configs
./linux/install.sh --dry-run
./linux/install.sh
./linux/install.sh --verify
```

If packages are missing, update CachyOS separately via its normal update workflow
before installing. The installer uses existing package databases without
refreshing them or launching a full system upgrade. It installs only missing
desktop dependencies and requires review before AUR builds. Decline any package
manager request to remove/replace an installed package; resolve conflicts using
CachyOS tools. It never changes repository configuration or performs boot
provisioning. Existing system packages, boot entries and previously installed
system hooks are not removed. If a previous branch installed a boot hook it
remains the owner's responsibility; this branch does not execute it explicitly.

Existing checkout: switch branches after committing/stashing your own changes.
Then run the installer above. `cpull` fast-forwards and invokes the same desktop
installer; `csync` deploys home config only, and `cdiff` previews changes.
The installer accepts `--profile vm|desktop|laptop`, `--dry-run`, `--apply`,
`--verify`, `--accept-candidate` (missing packages), and `--replace-existing`
(explicit permission to replace differing managed files with private backups).
No boot confirmation or repository provisioning flags are needed.

The current display manager and default system target are preserved. If SDDM is
already selected, committed login appearance is published using the existing
trusted helper; the greeter is not restarted. The explicit session_setup tool
is still available for users who choose to enable SDDM. Network, audio and
Bluetooth services required by the desktop are retained.

The previous Arch provisioning stages remain historical in PROGRESS.md and
ROADMAP.md. Their boot/repository instructions do not apply to this branch.

## Stage 2: selected configuration deployment (test home only)

Stage 2 is intentionally limited to a disposable private directory outside your real home. Use Chezmoi installed on the CachyOS test VM. The stage does not install packages, run Mise, alter shell or compositor state, or start/reload a session.

```sh
cd ~/configs
./linux/check.sh --require-chezmoi
test_home=$(mktemp -d)
./linux/sync.sh --test-home "$test_home" --profile vm --dry-run
./linux/sync.sh --test-home "$test_home" --profile vm --apply
./linux/sync.sh --test-home "$test_home" --verify
./linux/sync.sh --test-home "$test_home" --apply
```

Only successful apply saves the test home's profile. Subsequent calls may omit it. Default action is a diff; no selection state written during preview/verify. Actual files are managed by an ephemeral Chezmoi source built from each selected module's sibling `deploy.toml` (source-to-home-file mapping), not duplicated in the repository. No scripts, symlinks, hard-linked files, recursive removals or external sources are permitted. Inactive targets remain untouched. Currently the historically identical Mise config and two Yazi files are deployable. Foot has appearance placeholders; shell and compositor configs are deferred to later complete stages rather than deploying incomplete live configurations.

Existing differing files are refused by default. In the disposable home, inspect the diff before explicitly allowing replacement with `--replace-existing`. On failure the wrapper restores captured regular-file contents, modes, previous state and removes only newly created managed files/empty directories; retained backup JSON files contain pre-apply bytes and must remain private. After interruption use:

```sh
./linux/sync.sh --test-home "$test_home" --recover
```

Use an idle disposable home, not a shared or concurrently edited directory. Apply/recovery writers are serialized with a lock; previews are not a concurrent snapshot. The journal handles process interruptions but is not a filesystem snapshot or a power-loss guarantee; ACLs/xattrs are not captured. Standard home-relative targets only; nonstandard active XDG and real-home deployment are not supported in this stage. Live Chezmoi gate remains open until the genuine integration test runs without skips. Test doubles exercise Python transaction logic only.

Chezmoi references: https://www.chezmoi.io/reference/source-state-attributes/ and https://www.chezmoi.io/reference/commands/managed/ (target naming and file inventory); https://www.chezmoi.io/reference/commands/apply/ and https://www.chezmoi.io/reference/commands/verify/ (apply/verify).

## Stage 4: terminal workflow

The Stage 4 targets are now the selected Zsh rc and aliases, Foot base config, Starship prompt, Mise config, and Yazi settings/keymap. The source remains module-local. The only generated files are assembled in the temporary Chezmoi source: Zsh role flags come from the resolved selection; Foot font and padding come from the historical shared appearance style (colours still deferred to Stage 6). Real-home deployment is an explicit VM-only gate; no login shell changes, compositor startup, services or live reload.

```sh
./linux/check.sh --require-chezmoi
./linux/sync.sh --home --dry-run
./linux/sync.sh --home --apply
./linux/sync.sh --home --verify
zsh
```

Use this on the verified VM only. If existing differing targets are refused, inspect the preview and opt into replacement only after review (`--replace-existing` with apply; original bytes backed up privately). An interrupted apply can be recovered with `./linux/sync.sh --home --recover`. Normal user, account home, standard XDG paths, no symlinks/hardlinks. Existing edited/inactive files are not silently removed. `~/.zshrc.local` remains unmanaged. Only after confirming the shell works, optionally change login shell with `chsh -s /usr/bin/zsh`.

The Zsh aliases retain the historical intent except pi now performs a full package upgrade with installation, avoiding partial upgrades; Yazi's cwd temporary file is cleaned with a Zsh always block. Mise is activated only when selected; no development runtimes selected, so none installed. The original Starship prompt was replaced with the custom split Powerline prompt; its historical attribution and GPL-3.0 text remain in apps/starship. See appearance/README.md for the new prompt settings and live behaviour. Foot config check can run without a Wayland session; actual window rendering and desktop application launch are later-stage tests. References: https://man.archlinux.org/man/extra/foot/foot.1.en and https://github.com/andreumassanet/impasto .

### Copy-last transcript
`cl` copies the last completed command and its output, `cl N` the last N,
and `cl a` all completed blocks in the current recorded terminal. Copy requests
do not become transcript entries; repeating `cl` copies the same last real
command. Both `cpull` and `csync` close the active transcript block before
replacing Zsh, and direct same-process shell re-exec resumes a pending block.
Previously incomplete blocks cannot be reconstructed reliably. `c`/`clear`
clears the transcript, not ordinary shell history.

## Stage 5: Hyprland native desktop

The audited 0.57 Lua compositor modules, 82 native key definitions (ten workspaces with 0 = 10), layout cycle, input, monitor selection and visual baseline are deployed by Chezmoi. The authoritative shortcuts registry reserves shell actions without binding them prematurely. The compositor's launch commands derive from the central resolver (terminal argv prefix for Yazi), not a duplicate application list. F40 border/accent colours and shared style tokens seed the compositor; full theme selection, wallpaper, runtime styling including pixel/industrial profiles and Quickshell are not implemented here. No autostart or login manager changes.

Run from the repository root in the CachyOS VM, as the normal user, in a TTY before starting a graphical session:

```sh
git pull --ff-only
./linux/check.sh --require-chezmoi
./linux/sync.sh --home --dry-run
./linux/sync.sh --home --apply
./linux/sync.sh --home --verify
start-hyprland
```

The real Chezmoi runner checks the complete staged Lua configuration with `Hyprland --config <staged hyprland.lua> --verify-config` before touching target files; a nonzero status stops deployment. The upstream 0.57 entry point returns nonzero on config errors (https://github.com/hyprwm/Hyprland/blob/v0.57.0/src/main.cpp), and the Lua manager sets its module search directory from the explicitly selected config path (https://github.com/hyprwm/Hyprland/blob/v0.57.0/src/config/lua/ConfigManager.cpp). Actual executable/version behavior must still be tested in the VM; this host has no Hyprland. The shortcut registry accepts documented common key symbols, F1–F35 and supported mouse codes, rejects missing/unknown native IDs and duplicate global chords; contextual strings are descriptions, not active bindings.

A plain empty desktop without panel or wallpaper is expected. Super+Enter opens Foot; Super+E opens Yazi; Super+1/2/0 selects workspaces; Alt+Q gracefully closes a window; Super+Shift+Tab cycles layout; Super+Shift+E exits. From Foot run `hyprctl configerrors` and `hyprctl monitors`; check no errors and the expected resolution. If unable to open the terminal, switch to a TTY with Ctrl+Alt+F2. Do not enable SDDM, lock screen, wallpaper daemon or Quickshell yet. Native window, layout, monitor, input and application launches require actual session tests; mock dispatcher results are not compositor runtime evidence. See the progress document and retained test log.

## Stage 6: shared appearance

Restores the original F40, ISS and Pantheon wallpapers and fixed palettes,
with F40/fixed initially selected. The selected theme and palette mode are
persisted in the existing recoverable Chezmoi state and are independent of
the machine profile. An optional independent wallpaper choice persists too.
The profile schema supports shared style overrides and per-component
visual tokens/variant identifiers (details in [appearance/README.md](appearance/README.md)).
No Quickshell surface or additional custom process is installed. The
historical wallpaper daemon starts/reuses only on actual graphical session
startup or after a successful real-home apply in a live Hyprland session.

From the repository root on the verified VM, in Foot:

```sh
git pull --ff-only
./linux/check.sh --require-chezmoi
./linux/sync.sh --home --apply
./linux/sync.sh --home --verify
awww query
hyprctl configerrors
```

Then test theme switches:

```sh
./linux/sync.sh --home --theme iss --apply
./linux/sync.sh --home --theme pantheon --apply
./linux/sync.sh --home --theme f40 --palette wallpaper --apply
./linux/sync.sh --home --theme f40 --palette fixed --apply
```

A plain sync uses the saved appearance; preview with --dry-run before
changes if desired. Inspect pure generated data with
`python3 linux/appearance/generate.py --theme iss`. Independent wallpaper
example: `./linux/sync.sh --home --wallpaper iss --apply`; reset with
`--wallpaper default`. No package transactions during theme switching.

The file transaction verifies staged Hyprland and Foot configs, TOML/JSON
and Bash syntax, writes via Chezmoi, then commits the state; only after that
does an actual live-home apply update the running desktop. Compatible
theme-only changes update runtime data and changed native values in place;
functional native configuration changes reload Hyprland and code changes
restart only the personal shell. A failed refresh reports files committed and does
not pretend to undo session state. Session startup calls the same wallpaper
script; it serializes daemon startup per Wayland display, checks readiness
and preserves startup diagnostics under XDG_RUNTIME_DIR. No wallpaper
daemon is started from preview, verification, disposable-home deployments
or outside a live session. Actual output/rendering, process reuse, and app
theme loading still need VM verification. Open new Foot and Yazi windows
after a switch; in Zed select Personal Desktop manually once. Existing
Zed settings and unrelated files remain unmanaged. GTK/Qt, full shell
theming, login/lock styling and the requested pixel/reactor components
are deferred to their actual implementation stages.

## Stage 7: Quickshell foundation

Run from Foot inside the CachyOS VM:

```sh
git pull --ff-only
./linux/check.sh --require-chezmoi
./linux/sync.sh --home --apply
./linux/sync.sh --home --verify
qs ipc -c personal call desktop status
qs ipc -c personal call desktop togglePreview
```

The shell starts invisibly, with no permanent panel/dock/island. The
preview shows the retained controls and visual components sharing the
selected theme. Test filter, tabs, popup, toggle, slider, close/Escape
and reopen. No system settings are actually changed by the demonstration.
The real Quickshell smoke test requires a live Wayland session; if it
skips, the gate is not accepted. See [quickshell/README.md](quickshell/README.md)
for lifecycle, testing, and limitations. Stage 8 surfaces are explicitly
excluded. The rejected native acrylic refraction trial remains reverted;
the original appearance reference will be revisited separately once the
actual applicable surface is implemented.

## Stage 8A: resting panel and island

See [Quickshell README](quickshell/README.md). This is the first slice of Stage
8, based on the recovered saved Impasto layout: grouped rest bar, centered
attached clock/date island, workspace strip, actual tray and default audio
sink. The remaining status modules and expanded island are deferred, not
represented by placeholder icons. No new packages or global shortcuts.

## Lock-style SDDM login

The graphical-login installer provisions a narrowly scoped, root-owned SDDM publisher. Successful real-home appearance commits (including GUI theme changes, cpull and csync) synchronise the committed wallpaper and greeter tokens without restarting SDDM; live previews never publish. The first interactive deployment and changes to trusted code or wallpaper assets require normal administrator authentication. See [SDDM preview, update and recovery](sddm/README.md).
