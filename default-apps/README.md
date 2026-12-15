# Default applications

`apps.txt` is the selected everyday application profile. Edit its module names to add, remove or replace applications. Currently Brave, Zed and Yazi are selected. Every entry must have an executable `install.sh` in the matching sibling directory.

From the checkout root:

```sh
./default-apps/install.sh --list
./default-apps/install.sh
```

The profile installs each selected module in order and stops on errors. It does not uninstall deselected apps, change MIME/browser associations or install the Linux module. AUR packages still require source review. Individual modules can be installed separately.
