# Zed

Optional, independent editor module for Arch Linux.

From the repository root, run `./zed/install.sh` as your regular user. The installer uses the official Arch package and performs a full system upgrade to avoid partial upgrades. No Linux desktop configuration or Chezmoi setup is required.

Custom Zed settings, keymaps and themes are not yet present in this repository. Import only reviewed configuration files from the existing device when ready; do not copy login tokens, databases or session state. Add the reviewed files under `config/`; the installer automatically runs `./zed/link-configs.sh` to link settings, keymap and themes individually. It refuses differing local files or foreign symlinks rather than overwriting them. If no reviewed config is present, installation leaves existing settings alone.

## Optional shared desktop theme

The Linux theme engine can generate a dedicated `Configs Desktop` Zed theme
without editing `settings.json`, keymaps or existing themes. This is opt-in.
First update and bootstrap the Linux module. Use the existing regular Zed
configuration directories (not symlinked directories). Check that
`~/.config/zed/themes/configs-desktop.json` is absent or already owned by
this adapter; preserve any unrelated file before enabling.

```sh
mkdir -p ~/.config/zed/themes
touch ~/.config/zed/themes/.configs-theme
theme reload
```

Select **Configs Desktop** through Zed's theme selector. Future desktop theme
applications regenerate only that file; verify whether your installed Zed
version updates a selected theme live or requires reselecting/reopening it.
This adapter sets UI colours, not a complete syntax highlighting scheme.
Remove the marker to stop future updates; the generated theme is retained.
Do not link the generated filename from the independent editor module.
