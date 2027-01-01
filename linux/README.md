# Linux

System setup and orchestration. Stages 1–4 accepted on the VM; Stage 5 implemented with runtime verification pending.

- `selections.toml`: editable system and role/application selections. Historical Stage 7 app choices are a candidate, not permission to install; kernel choices are now user-approved.
- `packages.toml`: central Arch package mapping for base, reusable application/shell modules, profiles and future selected kernels. The historical package inventory is retained for comparison, not claimed minimal.
- `components/`: Linux-owned shell configuration metadata.
- `../apps/*/module.toml`: independent application capabilities; package lists belong in the central manifest.
- `../hardware/*/profile.toml`: per-machine selection overrides; optional monitors.lua overrides the nonempty shared fallback.
- `tools/resolve.py`: Python 3.11+, no dependencies beyond standard library, no writes or installation.

From repository root:

```sh
python3 linux/tools/resolve.py --profile vm
python3 linux/tools/resolve.py --all
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s linux/tests -v
```

The resolver's `install_ready: false` flag remains conservative: physical hardware and end-to-end fresh-install acceptance are still open. See [progress](../PROGRESS.md) for current checkpoints; historical instructions below record individual stages.

## Current unified installer (Stage 11S)

Start with a **bootable plain x86_64 Arch installation**, a normal user with
working sudo, Internet access, and a recovery backup. This does not partition,
format, convert firmware mode or install Arch itself.

Fresh machine:

```sh
sudo pacman -Syu --needed git
git clone https://github.com/Eillcon/configs.git ~/configs
cd ~/configs
./linux/install.sh
```

Existing machine after obtaining this revision:

```sh
cd ~/configs
./linux/install.sh --pull
```

The no-argument installer detects VM/desktop/laptop (DMI chassis and battery),
GPU policy, live BIOS/UEFI and mounted filesystems. It prints the plan, requests
approval for the full package upgrade and recovery review, and offers required
repository setup. AUR sources are reviewed before each new or newer selected
build; existing matching/newer versions are not rebuilt. Python is bootstrapped
with full-upgrade approval if absent. Existing trusted repositories and unrelated
applications/configurations are preserved. No ignored package failures or
automatic reboot; sudo/packaging failures stop dependent work.

The same invocation reconciles selected packages/kernel module trees, deploys
and verifies the standard account home through Chezmoi, provisions the committed
login/desktop appearance, configures the selected login shell and Mise, and
enables appropriate system/user services for subsequent use. Already configured
services and unchanged files are not needlessly reinstalled. Existing network
managers are not disabled, and a conflict is explicitly deferred. The installer
asks before replacing conflicting managed home files (private backups retained).
No automatic login, live SDDM restart or forced networking change. `cpull` now
calls `install.sh --pull`; `csync` remains configuration-only. `--pull`
fast-forwards and refuses divergent/conflicting local histories; it never stashes
or resets. The current checkout is authoritative when no pull is requested.

Read-only plan and local verification:

```sh
./linux/install.sh --dry-run
./linux/install.sh --verify
```

Explicit `--profile vm|laptop|desktop` overrides chassis detection, but
virtual/physical mismatches and unsupported GPU policies remain rejected. The
desktop GPU mapping is now hardware-driven, retaining the approved NVIDIA model
and driver-conflict safeguards. Unattended apply still requires
`--accept-candidate --confirm-boot`, any needed repository authorizations, and
interactive review for new/updated AUR packages. A plan/verify cannot be combined
with `--pull`. A failed or skipped required stage returns nonzero. A safely
deferred unsupported boot/network integration is printed separately; it is not
a claim that the affected feature works.

**Boot compatibility:** The VirtualBox BIOS VM is not an EFI system even when
a FAT partition is mounted at /boot. On a recognised existing generated GRUB
configuration the installer checks that stock Arch and selected split kernel
and initramfs entries exist; if needed, it stages a new generated menu, runs
grub-script-check, checks for recovery kernels/external entries, backs up the old
menu and replaces it. It never runs grub-install, writes MBR/GPT or toggles
firmware. A changed GRUB package version in the same transaction defers menu
regeneration for loader-version review. BIOS Limine and its Plymouth UKI
integration are explicitly deferred, not silently reported complete. A known
UEFI Btrfs /boot FAT layout with existing stock UKI, systemd-boot recovery,
cmdline and Secure Boot disabled may provision the separate Limine entry,
including on physical hardware after explicit plan/backup approval. Unknown
layouts preserve their existing bootloader. Existing canonical UKI preset and
root guards still apply; no automatic switch to Limine default. Physical
boot/runtime acceptance remains pending. See the Limine section for explicit
one-shot boot, activation and rollback controls.

Historical stage instructions below describe earlier checkpoints and are not
additional mandatory install commands.
---

## Stage 2: selected configuration deployment (test home only)

Stage 2 is intentionally limited to a disposable private directory outside your real home. Install Chezmoi from the Arch repositories on the test VM first. The stage does not install packages, run Mise, alter shell or compositor state, or start/reload a session.

```sh
cd ~/configs
sudo pacman -Syu --needed chezmoi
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

## Stage 3: package installation (checkpoint; dry run first)

The selected kernel order is `linux-cachyos`, `linux-cachyos-lts` in selections.toml. Stock `linux`/`linux-lts` and optional `linux-cachyos-rt-bore`/`linux-cachyos-rt-bore-lto` are mapped alternatives. Edit the kernel array to add/switch; the installer never removes existing kernels or sets boot default. A bootable fallback must be established separately. RT-Bore-LTO requires an appropriate configured optimized repository and CPU; not a default.

```sh
./linux/install.sh --profile vm --dry-run
```

Run on a snapshot of an actual bootable plain x86_64 Arch VM. The dry run requires Python, reports package choices, installed/missing packages, GPU and repository status, and performs no package changes. For actual apply, Python bootstrap is available only with explicit apply/accept/boot confirmation; it performs a full upgrade, so inspect boot mounts, recovery snapshot and Arch News first. No partial upgrade.

CachyOS kernel repository provisioning is opt-in via `--enable-cachyos`. The generic x86_64 repository is placed **after** all existing Arch repositories to preserve normal package precedence. The full upstream fingerprint is checked before local trust is granted, package signatures must be required/trusted, and the keyring and kernel packages are explicitly repository-qualified. The repo permits normal upgrades, but is not enabled for unqualified install/dependency selection; unresolved dependencies fail rather than changing repo priority. This is a conservative rework-specific strategy, not the official full optimization setup. No guarantee of strict package isolation: Pacman trust is system-wide, and repository upgrades may affect matching installed packages absent from Arch. No signature relaxation, CPU architecture rewrite, or replacement of Pacman. Multilib can be enabled with `--enable-multilib` only for the stock commented stanza. Existing repository order is not changed. Config replacement is atomic with a numbered/random-suffix backup of original bytes and metadata; key import and package transactions are not atomic with the config. No automatic rollback of a failed package upgrade. Sources: https://wiki.cachyos.org/features/optimized_repos/ ; https://github.com/CachyOS/wiki/blob/next/src/content/docs/cachyos_basic/download.mdx (full fingerprint); https://man.archlinux.org/man/pacman.conf.5 (priority, signature and Usage semantics); https://man.archlinux.org/man/pacman-key.8 . Real repository setup remains unverified.

Once repo setup, boot mounts and plan are reviewed, use only on the test VM:

```sh
./linux/install.sh --profile vm --apply --accept-candidate --confirm-boot --enable-cachyos
./linux/install.sh --profile vm --verify
```

The script installs explicit native packages via a full Pacman upgrade and asks for each missing AUR package's source review before building as the normal user. It checks installed names and kernel module trees; NVIDIA supported-device plan uses DKMS across selected and existing supported kernel trees, checks module versions after native and AUR transactions. Unknown physical GPU, VM misclassification and incompatible existing NVIDIA families fail closed. No package removal, bootloader changes, desktop deployment or service activation. No assertion of bootability; actual boot entry and initramfs verification, real package transactions, firmware/microcode and service setup are pending. Do not run on your daily driver.

### Confirmed header dependency exception

Generic main CachyOS headers require pahole >=1:1.32-2; at the VM test Arch supplied 1:1.32-1. The main kernel mapping now requests the compatible `cachyos/pahole` explicitly in the same full upgrade. This is a narrowly scoped vendor dependency, not a switch in repository precedence. See the Stage 3 progress evidence for official package metadata. Do not skip required kernel headers or install a dependency in a separate partial upgrade; reassess this override as upstream versions change.

### Stage 3 boot gate: observed Archinstall UKI VM

The user's VM has systemd-boot, /boot-mounted ESP, a working Arch type #2 UKI, and CachyOS single-default mkinitcpio presets using split initramfs output. For this specific layout, a guarded boot configuration tool prepares distinct persistent CachyOS UKIs, without replacing the Arch preset or its EFI image.

```sh
./linux/boot.sh --profile vm --dry-run
./linux/boot.sh --profile vm --apply
./linux/boot.sh --profile vm --verify
```

Only use on the snapshotted VM. Checks existing /boot ESP, Secure Boot disabled, current command-line file and stock UKI, selected installed kernels, actual kernel image files, supported preset structure and conservative free space. The existing root parameters are reused from /etc/kernel/cmdline, not guessed. Each new preset has a backup; existing default_image is commented and two separately named default_uki targets are configured. Existing split images are not deleted. Each mkinitcpio run is followed by PE sections/bootctl inspection and final entry-list verification. Existing Arch UKI hash is checked. New-target failure removes the failed build and restores its preset; prior successful new entry and backup retained. Do not edit concurrently. No bootloader installation, persistent default setting, signing or actual reboot is performed.

The tool is intentionally scoped to the observed VM layout. A different ESP mount, Secure Boot enabled, absent images, custom presets or unexpected layout stops operation for review. Test one-shot boot of each new entry before changing default; retain Arch recovery. References: https://wiki.archlinux.org/title/UKI ; https://man.archlinux.org/man/mkinitcpio.8 ; https://man.archlinux.org/man/bootctl.1 . Local tests are transformation/failure mocks only; actual UKI generation and boot remain unverified until the user runs them in the VM.

## Stage 4: terminal workflow

The Stage 4 targets are now the selected Zsh rc and aliases, Foot base config, Starship prompt, Mise config, and Yazi settings/keymap. The source remains module-local. The only generated files are assembled in the temporary Chezmoi source: Zsh role flags come from the resolved selection; Foot font and padding come from the historical shared appearance style (colours still deferred to Stage 6). Real-home deployment is an explicit VM-only gate; no login shell changes, compositor startup, services or live reload. The existing Arch recovery boot entry remains.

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

Run from the repository root in the Arch VM, as the normal user, in a TTY before starting a graphical session:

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

Run from Foot inside the verified Arch VM:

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

## Limine (Stage 11S extension; VM acceptance pending)

Limine uses the same persistent CachyOS and CachyOS LTS UKIs as systemd-boot,
including the existing Plymouth initramfs and embedded command line. The migration is restricted to the reviewed x86_64 Arch layout with UEFI,
Secure Boot disabled, a FAT ESP mounted at /boot, a Btrfs root, and the original
Arch/systemd-boot recovery entry. Physical machines must meet the same layout checks and require runtime acceptance. The installer installs the native packages and on compatible systems provisions a separate EFI executable and firmware entry. It never
overwrites EFI/BOOT, removes systemd-boot, or changes BootOrder automatically.

From the VM (take a VM snapshot first):

```sh
cd ~/configs
git pull --ff-only
./linux/install.sh --profile vm --dry-run
./linux/install.sh --profile vm --apply --accept-candidate --confirm-boot
./linux/sync.sh --home --apply
./linux/limine.sh --verify
sudo efibootmgr -v
./linux/limine.sh --try-next
sudo reboot
```

Select CachyOS in Limine. After successful login, verify `uname -r`,
`cat /proc/cmdline`, `sudo efibootmgr -v` (BootCurrent is Configs Limine)
and test the LTS entry with another `--try-next` reboot. Only then run
`./linux/limine.sh --activate` to put Limine first. The systemd-boot recovery
entry stays in the menu and firmware order. If boot fails, reset the VM and
select Linux Boot Manager via UEFI; BootNext is one-shot. From a working session
`./linux/limine.sh --rollback` puts systemd-boot first and clears BootNext.
Rollback changes firmware order only, leaving the working UKIs and both loaders
installed. No forced reboot is performed.

The root-owned manager and pacman hook refresh the Limine EFI binary/menu
after package changes; kernel presets continue to regenerate the shared UKIs.
The GUI, csync and cpull publish only committed theme tokens and approved
wallpaper IDs (WebP converted to bounded JPEG as the user during provisioning);
previews do not publish. Changes to trusted helper code/assets require normal
administrator approval in interactive cpull/csync. The passwordless rule is
limited to the fixed manager's `theme` argument. It accepts no file paths,
commands, raw menu lines, or arbitrary executable/config uploads. Any sync
failure is recorded in `~/.configs-rework-state/limine-sync-error.txt`.
Use `./linux/limine.sh --apply` to repair provisioning after installing packages.

### Btrfs recovery

After booting a selected kernel with its installed module tree, run
`./linux/limine.sh --snapshot` to create an explicitly requested writable
recovery root snapshot at the Btrfs top level and a matched UKI with embedded
snapshot subvolume ID. The snapshot root's fstab is adjusted and its shared ESP
mounted read-only. A new Limine menu entry appears. No automatic package
snapshots, Snapper installation, or destructive root rollback are performed;
the snapshot is a separately bootable recovery environment. Separate subvolumes
such as /home are not rolled back, and nested mounts containing /etc, /usr or
the pacman database are rejected. Do not update packages while booted into a
recovery snapshot. Boot back to regular CachyOS to return to the live root.
A limit of two snapshots protects ESP capacity. Remove an unwanted snapshot
from the live root with `./linux/limine.sh --delete-snapshot YYYYMMDDHHMMSS`,
using its exact menu ID. This deletes only the named recovery snapshot and UKI.

Validate recovery on the disposable VM before relying on it. Snapshot boot,
Plymouth visuals, actual firmware behaviour and physical hardware are not
covered by the host test suite.
