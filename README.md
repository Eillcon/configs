# Configs

Modular, independently installable configurations for Arch Linux. Clone once, then install only the modules you need. The root `.chezmoiroot` scopes Chezmoi to `linux/chezmoi`; sibling application modules are not deployed by the Linux bootstrap.

| Module | Install | Scope |
| --- | --- | --- |
| [linux](linux/INSTALL.md) | Follow the installation guide | OS and desktop configuration |
| [zed](zed/README.md) | `./zed/install.sh` | Optional editor |
| [brave](brave/README.md) | `./brave/install.sh` | Optional browser |

Run commands from the repository root. Review the Linux hardware and backup requirements before migration. App installers currently install packages only; custom app settings must be added separately from verified, sanitised source files. Never commit credentials, browser profiles, private history or generated runtime data. Arch package versions follow the rolling repositories, not a version lockfile.
