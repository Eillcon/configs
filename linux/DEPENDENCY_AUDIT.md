# Dependency and service audit

The manifest `packages/desktop.txt` currently contains 33 directly declared requirements. Categories below are primary roles, not disjoint transitive dependency trees. Do not remove a package because it appears in one category: some provide runtime libraries as well. Bootstrap still builds and validates locally, so its full prerequisite manifest remains unchanged.

| Role | Packages |
|---|---|
| Core session and graphical runtime | `mangowm`, `quickshell`, `qt6-imageformats`, `foot`, `hyprlock`, `xorg-xwayland`, `xdg-desktop-portal-gtk`, `glib2`, `gsettings-desktop-schemas`, `noto-fonts`, `ttf-jetbrains-mono-nerd` |
| System and device integration | `networkmanager`, `bluez`, `bluez-utils`, `pipewire`, `pipewire-pulse`, `wireplumber`, `wlr-randr` |
| Shell and reproducible configuration | `zsh`, `zsh-autosuggestions`, `zsh-completions`, `zsh-syntax-highlighting`, `starship`, `zoxide`, `fzf`, `eza`, `git`, `chezmoi`, `python` |
| Build and validation | `gcc`, `make`, `jq`, `qt6-declarative` |

## Fresh evidence

Run from the VM (normal user, live session):

```sh
./audit-dependencies.sh
./tests/C/sample.sh 30
```

The audit is read-only. It reports explicit packages outside the manifest,
foreign packages, reported orphans, running/enabled services, optional
backends and known retired paths. None of those categories is a removal
list. Historical packages/native.txt, aur.txt and installed.txt describe
an earlier VM and are not installation manifests.

## Candidates to review

- CUPS, printing helpers and Ghostscript: retain if printing or document
  workflows need them. A university workload may still need printing.
- SSH: retain on the VM for recovery and development; decide on the host
  separately. Never disable the remote access route during an SSH session.
- SDDM: retain until a replacement login path has been selected and tested.
- Firewall: preserve the security policy; do not disable for idle savings.
- Bluetooth, PipeWire, WirePlumber, NetworkManager and portals: retain
  essential device, audio and file-picker integration. Check screen-sharing
  portal selection; two backends can serve different interfaces.
- Removed features: retired controller-stream and four QML files may still
  exist in a deployed home. Inspect ownership and preserve copies before
  removal. KDE Connect, joyutils, Swappy and EasyEffects are only candidates
  if installed and unused by other workflows.
- Optional capture, OCR, manual recording, gaming and theming packages:
  install only if selected. ImageMagick remains shared by basic annotation
  and palette extraction. Qt6ct is optional; do not install for the audit.
- Shell convenience tools fastfetch, duf and dust are optional aliases.
  Retain or provide native fallbacks. Steam, Brave, Zed and Yazi have
  independent installation ownership.
- The optional weekly update-check timer is not required for the desktop.
  It must not be enabled automatically.

## Before removal

Use current package metadata and reverse dependencies (e.g. pacman -Qi,
pactree -r if present), inspect the proposed native transaction, and test
the affected workflow. Do not blindly remove every orphan, every foreign
package, or every explicit package outside the desktop manifest. Build
and test dependencies remain necessary while bootstrap compiles locally.
No package or service changes are authorised by this audit alone.

## Next

Compare fresh-login and warm-session PSS/CPU samples after the cleanup.
Only then investigate retained timers, unnecessary subprocesses or lazy
loading. Do not claim memory savings from deleting source alone.
