# Brave

Optional, independent browser module for Arch Linux. The `brave-bin` package is distributed through the AUR, not an official Arch repository.

From the repository root, run `./brave/install.sh` as your regular user. If the package is already installed, the script exits without rebuilding it. Otherwise it clones a fresh AUR checkout, prints the PKGBUILD and asks for approval before installing build prerequisites and invoking makepkg. Review all package sources and the PKGBUILD before approving; the checkout path is printed for inspection in another terminal. Future package updates are managed separately.

The installer does not modify browser settings or profiles. Use a separate, sanitised configuration or supported browser synchronisation for settings. Do not commit cookies, passwords, tokens, history or full browser profiles.

References: [Brave Linux instructions](https://brave.com/linux/), [AUR package](https://aur.archlinux.org/packages/brave-bin).
