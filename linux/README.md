# CachyOS desktop deployment

Start with an installed x86_64 CachyOS system, normal user and working sudo.

```sh
sudo pacman -Syu --needed git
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

The legacy Arch selections.toml, packages.toml and Chezmoi tooling are retained for reference, not used by this installer. Personal application preferences and shell aliases are not yet deployed by the shell-only installer.

Regression check: `python3 linux/tests/test_impasto_stripping.py`.

Fresh-install verification of the reduced manifests and physical hardware acceptance remain pending.
