# Impasto branch progress

## 2027-01-01 — CachyOS desktop-only foundation

Removed active kernel selection, GPU driver planning, custom repository provisioning, bootloader/UKI/Plymouth and Btrfs recovery tooling. The normal install path accepts an existing x86_64 CachyOS system and only installs missing desktop dependencies using existing repositories. No full OS upgrade or boot configuration is performed by the desktop installer. Home deployment remains Chezmoi-managed; committed SDDM appearance is published only when SDDM is already selected. Existing login manager, target, system packages and boot configuration are not migrated or removed. Both other branches and all vendored Impasto files remain intact.

Verification: `./linux/check.sh` ran 165 tests: 158 passed, 7 skipped (native Chezmoi/Hyprland/Foot/Quickshell/Starship and application runtime gates unavailable). `git diff --check` and installer shell syntax passed. No live CachyOS package transaction or desktop session was tested. Historical Arch provisioning records are not instructions for this branch.

Next: integrate the selected Impasto island and notification interfaces into the original personal shell, preserving the resting layout, themes and keybinds. No dock.
