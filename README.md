# Configs

Modular, independently installable configurations for Arch Linux. Clone once, then install only the modules you need. The root `.chezmoiroot` scopes Chezmoi to `linux/chezmoi`; sibling application modules are not deployed by the Linux bootstrap.

| Module | Install | Scope |
| --- | --- | --- |
| [default-apps](default-apps/README.md) | `./default-apps/install.sh` | Selected optional applications |
| [linux](linux/INSTALL.md) | Follow the installation guide | OS and desktop configuration |
| [zed](zed/README.md) | `./zed/install.sh` | Optional editor |
| [brave](brave/README.md) | `./brave/install.sh` | Optional browser |
| [yazi](yazi/README.md) | `./yazi/install.sh` | Optional file manager |

Run commands from the repository root. Review the Linux hardware and backup requirements before migration. Linux bootstrap automatically links compatible static settings; copied theme inputs and generated files remain separate. Zed links reviewed settings when supplied in its module; Brave currently installs only its package. Custom app settings must be added separately from verified, sanitised source files. Never commit credentials, browser profiles, private history or generated runtime data. Arch package versions follow the rolling repositories, not a version lockfile.
