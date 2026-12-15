# Zed

Optional, independent editor module for Arch Linux.

From the repository root, run `./zed/install.sh` as your regular user. The installer uses the official Arch package and performs a full system upgrade to avoid partial upgrades. No Linux desktop configuration or Chezmoi setup is required.

Custom Zed settings, keymaps and themes are not yet present in this repository. Import only reviewed configuration files from the existing device when ready; do not copy login tokens, databases or session state. Add the reviewed files under `config/`; the installer automatically runs `./zed/link-configs.sh` to link settings, keymap and themes individually. It refuses differing local files or foreign symlinks rather than overwriting them. If no reviewed config is present, installation leaves existing settings alone.
