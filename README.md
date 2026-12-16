# Personal desktop — plugin approach

Fresh native Mango + Noctalia v5 integration candidate. This branch intentionally drops the old custom Quickshell desktop; old branches are preserved. Not a distribution. No runtime acceptance test has been performed yet.

## First install (fresh Arch/CachyOS VM)
Use a separate VM or checkout, not the running old desktop: its managed symlinks may break if the branch is switched in place. Keep a working TTY/login recovery path and snapshot. Install Git and Python 3.11+ if absent. Review defaults.toml. Steam requires multilib; remove Steam from additional selections if not using it. Run:
```sh
./check.sh
./install.sh
./install.sh --apply
```
Plan is read-only; apply performs a full native package upgrade, explicitly reviewed AUR build for Brave, Noctalia config validation and guarded deployment. Never run as root. Existing unmanaged or locally modified configs are refused, not silently replaced. Changed previously managed files receive a local backup before deployment. To add app configuration, put files in the module and declare [[deploy]] source/base/target entries in module.toml. Use a clean account for first test. The installer keeps the current kernel, GPU stack and login manager. It does not enable or change network/Bluetooth services automatically; configure these on the host where needed. Run `mango` from an authenticated TTY (or choose the packaged Mango session at login). Use Super+Space for launcher, Super+Return terminal, Super+E Yazi, Super+B browser, Super+comma settings. Super+Ctrl+Shift+Q exits Mango. Keep a TTY available until lock and resume are verified. No automatic reboot.

## Layout
- defaults.toml selects roles and additional apps. Independent apps/ modules retain inactive configs. Current Zed settings are a minimal candidate: existing repository did not contain actual user settings. Brave installs only the app; private browser profiles never belong in Git.
- linux/ contains native compositor, shell, wallpaper, theme and plugin policy. The native launcher also exposes /project and /action providers. No custom shell, package manager, kernel or ISO.
- hardware/ and machines/ reserve portable device and local machine settings.
- tools/desktopctl.py is a small on-demand Python helper, not a service. `~/.local/bin/desktopctl app editor` resolves the chosen role; `desktopctl project example` opens an edited named preset, not process restoration.

## Synchronisation
`./sync.sh status`, `./sync.sh capture` (private Noctalia export), review portable values, merge into config source and use ordinary Git commit, `./sync.sh push`. On the second computer `./sync.sh pull` then `./install.sh --config-only`. No force-pull, automatic commit, secret import or deletion of GUI state. The native GUI overlay can mask a shared config: review and reconcile it explicitly. Generated app themes may alter includes; resolve differences before redeploying. This is a deliberate review-based sync, not automatic two-way syncing.

## Trial and limits
Read audits/PLUGIN_DEPENDENCY_AUDIT.md and audits/TRIAL_DECISIONS.md. Initial install fetches the exact revisions in linux/plugins/selected.toml and activates Notes, Timer, Lyrics and Game Launcher from local selected directories; rolling updates are disabled. Source inspection was limited to manifests and targeted file scans, not a full security review. Lyrics can send track metadata to online providers, and Game Launcher compiles a local helper and can request Steam artwork. Other plugins remain conditional. Existing apps, native calculator, notifications, media, clipboard, wallpaper, settings, native lock and capture are intended to work through Noctalia. A single inset concave bar and grouped capsules approximate the island; four-visible workspace cap, exact morph, full app theming, launcher comparison, saved current window geometry, game lifecycle, recording, controller widget and cross-distro support remain test/integration work. Three old wallpapers and legacy palettes preserved. No system-wide auth or boot splash changes. No claims of measured performance. See docs/ACCEPTANCE.md.
