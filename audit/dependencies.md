# Explicit dependency audit

These are resolver results from the pinned tree, not an installed-package inventory. Classifications are static ownership/use categories, not removal recommendations. No Arch repositories, AUR metadata, provider selection, version compatibility, real dependency closure or service activation could be verified in this Debian environment. Dynamic GPU detection and AUR build prerequisites are additional. See A05–A07, A11–A14, A20, A26, A35 and A37.

| Package | Origin (line) | Selected profiles | Classification |
|---|---|---|---|
| 7zip | apps/yazi/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| accountsservice | linux/packages.txt:20 | desktop, laptop, vm | session integration not activated by installer |
| awww | linux/packages.txt:13 | desktop, laptop, vm | bootstrap / invoked |
| bibata-cursor-theme-bin | linux/packages.txt:76 | desktop, laptop, vm | appearance / font support |
| bluez | linux/packages.txt:36 | desktop, laptop, vm | session integration not activated by installer |
| bluez-utils | linux/packages.txt:37 | desktop, laptop, vm | session integration not activated by installer |
| brave-bin | apps/brave/module.toml:8 | desktop, laptop, vm | selected app / feature utility |
| brightnessctl | linux/packages.txt:45 | desktop, laptop, vm | native device shortcuts |
| cava | linux/packages.txt:49 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| chezmoi | linux/packages.txt:7 | desktop, laptop, vm | bootstrap / invoked |
| ddcutil | linux/packages.txt:46 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| fd | linux/packages.txt:54, apps/yazi/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| ffmpeg | linux/packages.txt:56, apps/yazi/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| ffmpegthumbnailer | linux/packages.txt:57 | desktop, laptop, vm | selected app / feature utility |
| foot | apps/foot/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| fzf | apps/yazi/module.toml:7, apps/zsh/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| gamemode | apps/gamemode/module.toml:7 | desktop, laptop | selected app / feature utility |
| git | linux/packages.txt:61 | desktop, laptop, vm | bootstrap / invoked |
| grim | linux/packages.txt:51 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| hyprland | linux/packages.txt:10 | desktop, laptop, vm | bootstrap / invoked |
| hyprshutdown | linux/packages.txt:48 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| hyprsunset | linux/packages.txt:47 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| imagemagick | linux/packages.txt:52, apps/yazi/module.toml:7 | desktop, laptop, vm | bootstrap / invoked |
| inter-font | linux/packages.txt:72 | desktop, laptop, vm | appearance / font support |
| lib32-gamemode | apps/gamemode/module.toml:7 | desktop, laptop | selected app / feature utility |
| lib32-nvidia-utils | hardware/desktop/packages.txt:4 | desktop | profile graphics selection |
| libpulse | linux/packages.txt:33 | desktop, laptop, vm | native device shortcuts |
| lutris | apps/lutris/module.toml:7 | desktop, laptop | selected app / feature utility |
| mesa | hardware/vm/packages.txt:3 | vm | profile graphics selection |
| mise | apps/mise/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| networkmanager | linux/packages.txt:34 | desktop, laptop, vm | session integration not activated by installer |
| noto-fonts | linux/packages.txt:73 | desktop, laptop, vm | appearance / font support |
| noto-fonts-emoji | linux/packages.txt:74 | desktop, laptop, vm | appearance / font support |
| nvidia-utils | hardware/desktop/packages.txt:3 | desktop | profile graphics selection |
| pipewire | linux/packages.txt:29 | desktop, laptop, vm | native device shortcuts |
| pipewire-alsa | linux/packages.txt:32 | desktop, laptop, vm | native device shortcuts |
| pipewire-pulse | linux/packages.txt:31 | desktop, laptop, vm | native device shortcuts |
| playerctl | linux/packages.txt:63 | desktop, laptop, vm | native device shortcuts |
| polkit | linux/packages.txt:40 | desktop, laptop, vm | session integration not activated by installer |
| poppler | apps/yazi/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| power-profiles-daemon | linux/packages.txt:39 | desktop, laptop, vm | session integration not activated by installer |
| python | linux/packages.txt:60 | desktop, laptop, vm | bootstrap / invoked |
| qt6-imageformats | linux/packages.txt:24 | desktop, laptop, vm | appearance / font support |
| qt6ct | linux/packages.txt:25 | desktop, laptop, vm | appearance / font support |
| quickshell | linux/packages.txt:11 | desktop, laptop, vm | bootstrap / invoked |
| ripgrep | linux/packages.txt:55, apps/yazi/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| sddm | linux/packages.txt:12 | desktop, laptop, vm | session integration not activated by installer |
| starship | apps/starship/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| steam | apps/steam/module.toml:7 | desktop, laptop | selected app / feature utility |
| ttf-jetbrains-mono-nerd | linux/packages.txt:71 | desktop, laptop, vm | appearance / font support |
| unicode-cldr-annotations | linux/packages.txt:59 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| unicode-emoji | linux/packages.txt:58 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| upower | linux/packages.txt:38 | desktop, laptop, vm | session integration not activated by installer |
| vulkan-swrast | hardware/vm/packages.txt:4 | vm | profile graphics selection |
| wf-recorder | linux/packages.txt:53 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| whitesur-icon-theme | linux/packages.txt:75 | desktop, laptop, vm | appearance / font support |
| wireplumber | linux/packages.txt:30 | desktop, laptop, vm | native device shortcuts |
| wl-clipboard | linux/packages.txt:50 | desktop, laptop, vm | retained / future-feature candidate; no proven Stage 7 invocation |
| wpa_supplicant | linux/packages.txt:35 | desktop, laptop, vm | session integration not activated by installer |
| xdg-desktop-portal | linux/packages.txt:14 | desktop, laptop, vm | session integration not activated by installer |
| xdg-desktop-portal-gtk | linux/packages.txt:16 | desktop, laptop, vm | session integration not activated by installer |
| xdg-desktop-portal-hyprland | linux/packages.txt:15 | desktop, laptop, vm | session integration not activated by installer |
| xdg-terminal-exec | linux/packages.txt:19 | desktop, laptop, vm | session integration not activated by installer |
| xdg-user-dirs | linux/packages.txt:18 | desktop, laptop, vm | session integration not activated by installer |
| xdg-utils | linux/packages.txt:17 | desktop, laptop, vm | session integration not activated by installer |
| yazi | apps/yazi/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| zed | apps/zed/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| zoxide | apps/zsh/module.toml:7 | desktop, laptop, vm | selected app / feature utility |
| zsh | apps/zsh/module.toml:7 | desktop, laptop, vm | selected app / feature utility |

## Exact resolver output

### desktop: 64 native / 3 AUR

Native: 7zip, accountsservice, awww, bluez, bluez-utils, brightnessctl, cava, chezmoi, ddcutil, fd, ffmpeg, ffmpegthumbnailer, foot, fzf, gamemode, git, grim, hyprland, hyprshutdown, hyprsunset, imagemagick, inter-font, lib32-gamemode, lib32-nvidia-utils, libpulse, lutris, mise, networkmanager, noto-fonts, noto-fonts-emoji, nvidia-utils, pipewire, pipewire-alsa, pipewire-pulse, playerctl, polkit, poppler, power-profiles-daemon, python, qt6-imageformats, qt6ct, quickshell, ripgrep, sddm, starship, steam, ttf-jetbrains-mono-nerd, unicode-cldr-annotations, unicode-emoji, upower, wf-recorder, wireplumber, wl-clipboard, wpa_supplicant, xdg-desktop-portal, xdg-desktop-portal-gtk, xdg-desktop-portal-hyprland, xdg-terminal-exec, xdg-user-dirs, xdg-utils, yazi, zed, zoxide, zsh

AUR: bibata-cursor-theme-bin, brave-bin, whitesur-icon-theme

### laptop: 62 native / 3 AUR

Native: 7zip, accountsservice, awww, bluez, bluez-utils, brightnessctl, cava, chezmoi, ddcutil, fd, ffmpeg, ffmpegthumbnailer, foot, fzf, gamemode, git, grim, hyprland, hyprshutdown, hyprsunset, imagemagick, inter-font, lib32-gamemode, libpulse, lutris, mise, networkmanager, noto-fonts, noto-fonts-emoji, pipewire, pipewire-alsa, pipewire-pulse, playerctl, polkit, poppler, power-profiles-daemon, python, qt6-imageformats, qt6ct, quickshell, ripgrep, sddm, starship, steam, ttf-jetbrains-mono-nerd, unicode-cldr-annotations, unicode-emoji, upower, wf-recorder, wireplumber, wl-clipboard, wpa_supplicant, xdg-desktop-portal, xdg-desktop-portal-gtk, xdg-desktop-portal-hyprland, xdg-terminal-exec, xdg-user-dirs, xdg-utils, yazi, zed, zoxide, zsh

AUR: bibata-cursor-theme-bin, brave-bin, whitesur-icon-theme

### vm: 60 native / 3 AUR

Native: 7zip, accountsservice, awww, bluez, bluez-utils, brightnessctl, cava, chezmoi, ddcutil, fd, ffmpeg, ffmpegthumbnailer, foot, fzf, git, grim, hyprland, hyprshutdown, hyprsunset, imagemagick, inter-font, libpulse, mesa, mise, networkmanager, noto-fonts, noto-fonts-emoji, pipewire, pipewire-alsa, pipewire-pulse, playerctl, polkit, poppler, power-profiles-daemon, python, qt6-imageformats, qt6ct, quickshell, ripgrep, sddm, starship, ttf-jetbrains-mono-nerd, unicode-cldr-annotations, unicode-emoji, upower, vulkan-swrast, wf-recorder, wireplumber, wl-clipboard, wpa_supplicant, xdg-desktop-portal, xdg-desktop-portal-gtk, xdg-desktop-portal-hyprland, xdg-terminal-exec, xdg-user-dirs, xdg-utils, yazi, zed, zoxide, zsh

AUR: bibata-cursor-theme-bin, brave-bin, whitesur-icon-theme

## Runtime and conditional dependency gaps

- Python is needed before bootstrap can run; Git needed for obtaining source. Kernel, update and boot verification remain deliberately out of historical scope.
- The installer derives extra graphics packages and headers from hardware/kernel state and may add base-devel for AUR compilation. Exact final package list cannot be determined without the target machine.
- Qt6 modules are transitive according to manifest comments, but actual installed Qt/Quickshell import closure is unverified.
- Audio, login, network and device packages alone do not enable services; no live test.
- AUR package name, package-base and PKGBUILD version/provenance must be verified on real Arch; no arbitrary package source was fetched.
- Duplicate explicit packages are deduplicated in the plan. Removing them without checking selected-app needs would be premature.
