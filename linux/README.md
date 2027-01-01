# Personal desktop on CachyOS

This branch deploys the original personal Hyprland/Quickshell desktop from
`main`, not Impasto. CachyOS owns OS installation, updates, repositories,
drivers, kernel, bootloader, initramfs, boot splash, filesystems and tuning.
The repository owns desktop configuration, selected applications, appearance
and the associated desktop services. It does not remove packages or install
another OS. Historical Arch provisioning instructions are retained on `main`
and are not applicable here.

## Install on a clean CachyOS VM (or existing CachyOS system)

Install CachyOS using its normal installer, with a normal user, sudo and a
working network. A minimal system with no other graphical desktop is preferred;
if using the Hyprland option, install and test from a TTY rather than from the
stock running desktop. Ensure SDDM is the chosen display manager (or that
none is configured). Take a VM snapshot first. Use the distro's normal update
workflow independently of this repository:

```sh
sudo pacman -Syu --needed git python
git clone --branch cachyos-native https://github.com/Eillcon/configs.git ~/configs
cd ~/configs
./linux/install.sh --profile vm --dry-run
./linux/install.sh --profile vm --system-updated
./linux/install.sh --profile vm --verify
```

Omit `--profile vm` on physical machines for automatic desktop/laptop
detection. The VM profile omits gaming apps. Review package and file changes
when prompted. Where different home files already exist, Chezmoi shows a
diff and retains private backups on approved replacement. Foreign symlinks
are refused rather than overwritten. Keep any other desktop session as a
fallback; the installer does not remove existing packages/configuration.
For existing `~/configs` checkouts, commit/back up local changes and switch
to the new branch instead of cloning into an existing directory.

The installer uses the distribution's configured repository priorities,
prefers repository packages over new AUR builds, and detects missing packages
before any write. Only missing dependencies are installed, using the existing
synced package database. It does not run a full OS update or refresh databases.
Always complete a full CachyOS update before installing missing dependencies;
`--system-updated` confirms this prerequisite, not a request for an update.
Pending updates from the local database block the transaction. If native
packages are unavailable (e.g. multilib is not configured), resolve through
CachyOS before proceeding. Never approve package-manager requests to remove
conflicting packages as part of this migration. AUR builds require interactive
source review; installed AUR packages are retained and maintained separately.
Normal distro package hooks/dependency handling remain under pacman control.
A legacy configs-owned boot hook blocks new package transactions; migrate on a
clean CachyOS system rather than altering an existing Arch boot installation.

`--accept-candidate` skips the selected-desktop confirmation; it does not
authorize package removals, AUR builds, or replacing home files.
`--replace-existing` explicitly approves the replacement of differing managed
home files with private backups. No automatic reboot, live SDDM restart,
display-manager replacement or network-manager shutdown occurs.

The installer provisions the root-owned committed SDDM appearance publisher,
VM greeter adapter, UWSM session selection, login shell and desktop services.
A custom display manager, higher-priority SDDM theme, or incompatible VM display
hook is reported rather than silently changed. Stock desktop autostarts from
other sessions are not removed. Use a minimal installation to avoid unnecessary
overlap; do not run Waybar or another shell in the personal session.

## Verify

After successful installation, log out/reboot normally and select **Hyprland
(UWSM)** in SDDM. Open Foot with Super+Enter, then:

```sh
cd ~/configs
./linux/install.sh --profile vm --verify
./linux/sync.sh --home --verify
./linux/check.sh --require-chezmoi
hyprctl configerrors
hyprctl monitors
qs ipc -c personal call desktop status
```

Expected: no compositor config errors, correct monitor mode, personal shell IPC
responds, deployment verification succeeds. Test launcher, workspaces, controls,
Wi-Fi/Bluetooth/audio, notifications, clipboard, capture, lock, power menu,
Foot/Starship, Yazi and browser/editor role launches. In settings test theme
preview, Discard, Apply, individual reset, preset reset and wallpaper; check
Foot and the desktop follow the committed appearance. Log out and confirm
SDDM uses the committed appearance, then log back in to verify no duplicate
shells. Test suspend/resume separately. Actual hardware and clean CachyOS
package/runtime acceptance are distinct from automated tests.

## Routine maintenance

- `cpull`: fast-forward the checked-out branch and reconcile missing desktop
  packages, configuration and desktop services. Local conflicting edits stop
  the pull; it never resets/stashes.
- `csync`: configuration-only apply (including committed SDDM appearance).
- `cdiff`: configuration preview; `cpush`: review and commit/push local changes.
- `./linux/install.sh --dry-run`: read-only package and profile plan.
- `./linux/install.sh --verify`: installation and committed-file verification.
- `./linux/sync.sh --home --recover`: recover an interrupted home transaction.
- CachyOS updates: use your normal OS update workflow independently.

Themes, settings, app roles and shortcuts use the same canonical source and
transactional Chezmoi pipeline as main. See [appearance](appearance/README.md),
[settings](settings/README.md), [Quickshell](quickshell/README.md) and
[SDDM](sddm/README.md) for details and recovery. SDDM automatic publishing
still uses a fixed root-owned helper with bounded committed data; previews
never publish. No boot appearance publication is performed.

## Development checks

```sh
python3 linux/tools/resolve.py --all
./linux/check.sh
test_home=$(mktemp -d)
./linux/sync.sh --test-home "$test_home" --profile vm --dry-run
./linux/sync.sh --test-home "$test_home" --profile vm --apply
./linux/sync.sh --test-home "$test_home" --verify
```

Disposable-home integration requires installed Chezmoi, Hyprland and the
selected application validators; test doubles do not establish runtime
acceptance. The selected profile and appearance persist only on successful
apply. No separate deployment mechanism is introduced.
