# Personal desktop — plugin approach

Mango + Noctalia with modular apps, hardware and machine settings. Private data never belongs in the repo (including if the repo is public). Prior branches preserve the earlier desktop.

## Install / update

Use a fresh Arch/CachyOS VM or a separate checkout, not an old desktop whose config is linked into another branch. On an existing installation, close the desktop before applying changes where possible. Keep a TTY recovery route. Steam requires multilib.

```sh
sudo pacman -Syu --needed chezmoi
./check.sh
./install.sh
./install.sh --apply
```

If packages and pinned plugins are installed already, use `./install.sh --config-only`. Chezmoi shows the actual diff; type `apply` to confirm. Existing selected files are backed up under ~/.local/state/personal-desktop/backup-*. A previous Python deployment can be migrated directly with this command: no old hash ledger is consulted, no manual renaming of Foot config is needed. Any old .backup files are left untouched. Mango and Noctalia validate before apply. Start Mango from a clean TTY/login afterwards.

`./install.sh --diff` previews with Chezmoi only. No automatic removal of apps or unmanaged configs.

## Structure and ownership

- defaults.toml is the single application selection manifest. apps/<name>/module.toml defines packages, command and deployment mappings; inactive app configurations stay in Git.
- linux/ owns Mango, Noctalia, wallpaper, themes, system package preferences, plugins and workspace presets.
- hardware/ and machines/ hold reusable device profiles and machine-specific preferences.
- Bash assembles a temporary native Chezmoi source-state directory from selected modules. Chezmoi parses TOML, previews changes and copies files to their final destinations. No custom destination-file copier, Python interpreter requirement, hash ledger or background service. The staging tree is disposable: edit the repository's original module files, not staged files.
- Noctalia owns generated ~/.config/foot/themes/noctalia and ~/.config/mango/noctalia.conf. Their include lines are tracked in the static config; Chezmoi create-only placeholders initialise missing generated files and never replace existing themes. Runtime state and GUI settings remain local.
- The launcher wrapper is Bash; `~/.local/bin/desktopctl app editor` resolves the active role. `desktopctl project example` opens a named preset (edit the directory first).

## Sync

`./sync.sh status`, `./sync.sh diff`, `./sync.sh capture` for a private Noctalia export, review portable fields and secrets, merge into source and commit only intended files, then `./sync.sh push`. On another machine use `./sync.sh pull` followed by `./install.sh --config-only`. GUI overrides can mask incoming settings; reconcile manually. No automatic staging or forced pull. Chezmoi's isolated state does not affect other Chezmoi installations.

## Scope

Arch family only for package installation; no OS installer, kernel, bootloader, PAM changes or automatic removal of existing packages. Python is not a direct dependency of this repo; upstream apps may require it transitively (e.g. Lutris), which is distinct from project code. Python-based optional controller integration is not enabled. Existing four pinned plugins retained; remaining gaps and runtime acceptance in docs/ACCEPTANCE.md and audits/. Native lock, exact notch, generated themes, gaming and multi-monitor behaviour still need runtime testing.
