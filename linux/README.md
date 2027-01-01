# CachyOS desktop deployment

Start with an installed x86_64 CachyOS system, normal user and working sudo.

```sh
sudo pacman -Syu --needed git python
git clone -b cachyos https://github.com/Eillcon/configs.git ~/configs
cd ~/configs
./linux/install.sh --dry-run
./linux/install.sh
```

Reboot or log out and select Hyprland. The installer deploys Impasto in shell-only mode and enables SDDM only if no display manager is configured. It does not configure the kernel, bootloader, PAM, boot splash or filesystem.

Updates: `./linux/install.sh --pull` (fast-forward only).
Configuration only: `./linux/sync.sh --home --apply`.
Preview configuration: `./linux/sync.sh --home --dry-run`.
Skip package installation: `./linux/install.sh --skip-packages`.

Package manifests are under impasto/packages: pacman.txt and aur.txt for desktop dependencies and apps-pacman.txt and apps-aur.txt for personal applications. Both sets are installed by default; removing a manifest entry does not uninstall anything.

Application roles and selected application packages come from the central selections.toml, packages.toml and apps module definitions. The OS-level sections of those files and the legacy Arch provisioning tools are not used by the CachyOS installer. Shell-only deployment imports managed home files through a separate Chezmoi source; user state is retained and conflicting local edits are reported as .new files. Personal theme overrides are in $XDG_STATE_HOME/quickshell/profile-overrides.json (default ~/.local/state/quickshell/profile-overrides.json).

Regression check: `python3 linux/tests/test_impasto_stripping.py`.

Fresh-install verification of the reduced manifests and physical hardware acceptance remain pending.
