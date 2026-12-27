# Linux

System setup and orchestration. Stage 1 rework: read-only resolver and centralized manifests.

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

The candidate plan always reports `install_ready: false`. No installer, Chezmoi deployment, shell configuration, actual package transactions or Stage 8 features are implemented by this checkpoint. Kernel choices, exact GPU policies, and phase-specific package requirements remain open. See [progress](../PROGRESS.md).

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

The Zsh aliases retain the historical intent except pi now performs a full package upgrade with installation, avoiding partial upgrades; Yazi's cwd temporary file is cleaned with a Zsh always block. Mise is activated only when selected; no development runtimes selected, so none installed. The Starship prompt is the retained historical Impasto-derived configuration, with its original attribution and GPL-3.0 text in apps/starship. Foot config check can run without a Wayland session; actual window rendering and desktop application launch are later-stage tests. References: https://man.archlinux.org/man/extra/foot/foot.1.en and https://github.com/andreumassanet/impasto .
