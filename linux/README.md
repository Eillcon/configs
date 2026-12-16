# Arch desktop

The current target is a daily-use v0.1. Start with the [stock Arch installation and recovery guide](INSTALL.md). The [roadmap](ROADMAP.md) tracks the release checks and the longer-term backlog.

## First login setup

Start with a bootable Arch installation, a regular account, graphics drivers, a working user bus, networking and a way to start Mango. Review `packages/desktop.txt` for required official repository packages. Optional applications are installed from their own modules. Package availability depends on the repositories configured on the machine. The VM uses CachyOS packages. The native, foreign (aur) and versioned installed lists are inventory snapshots produced by `pkg-save`. Do not replay those snapshots as installation instructions.

Run `./check.sh` from this directory to deploy into a temporary home, compile the engine with strict warnings, parse QML and Zsh, render all five templates for each palette and check Mango, Foot and JSON output. This uses the installed packages and does not start a desktop.

Run `./check.sh --all` for the additional recovery, engine and measurement tests. The default checks stay independent so bootstrap can run them without recursion.

Run `./tests/C/sample.sh 30` from the guest session to sample desktop PSS, private dirty memory, CPU ticks, system memory, process count and root storage. Pass explicit PIDs after the duration to restrict the sample. Record theme, output size and scale, client count, menu state and session age when comparing samples. The sampler needs visibility into the guest desktop processes and reads their `/proc` data without session IPC.

On an empty account with the dependencies installed, run `./bootstrap.sh` as that user before starting Mango. It checks dependencies, deploys Chezmoi sources, builds the engine and generates the Pantheon appearance files offline. The next session reads those files. Subsequent runs use a marker under the user's state directory and preserve the selected theme. First installation refuses conflicting files. Successful bootstrap links static Mango, Foot, Quickshell, GTK and Zsh files into the checkout. Theme inputs and generated outputs stay real files for the engine's validation and atomic publication. Use the default ~/.config location for now. The script does not set the login shell, configure services or repositories, install packages or alter boot settings.

The existing VM predates the bootstrap marker. After installing new manifest packages, run `./link-configs.sh` to migrate its static files. Differing local files require explicit confirmation and are backed up. Use targeted Chezmoi updates for copied theme inputs there. The parent checkout's .chezmoiroot selects linux/chezmoi. For a standalone checkout pass `--source "$PWD/chezmoi"` to Chezmoi.

### Prerequisite roles

The current bootstrap checks every entry in `packages/desktop.txt` with pacman. These roles describe why they are present. No package is installed by the scripts.

| Role | Packages and purpose |
|---|---|
| Deployment and checks | git and chezmoi for source and deployment, gcc and make for the C build, jq for JSON checks, qt6-declarative for qmlformat |
| Graphical session | mangowm includes mmsg, quickshell hosts the desktop, qt6-imageformats decodes WebP, foot and hyprlock provide terminal and lock, noto-fonts and ttf-jetbrains-mono-nerd supply typography |
| System controls | pipewire, pipewire-pulse and wireplumber serve native and PulseAudio clients. NetworkManager provides networking. Bluetooth requires a working BlueZ service and hardware. The QML controls use native Quickshell modules. |
| Optional applications | [Zed](../zed/) and [Brave](../brave/) are independent modules, not bootstrap dependencies. |
| Interactive shell | zsh, zsh-autosuggestions, zsh-completions, zsh-syntax-highlighting, starship, fzf, zoxide and eza |

Review the VM's repository order and package availability before reconstructing another machine. Check the login session, portal selection, audio routing and network separately. The shell respects your existing editor environment, then checks for an installed terminal editor. The ff, disk and usage aliases depend on fastfetch, duf and dust respectively. Those tools are outside the manifest. The optional Quickshell rebuild has separate build requirements below.

## Configuration and recovery

Before recovery, inspect the checkout and choose the source revision you intend to deploy. From `linux/`, use `./bootstrap.sh restore .config/mango/config.conf` for one file, `./bootstrap.sh restore .config/quickshell` for a component or `./bootstrap.sh restore` for all managed static files. Inspect the preview before typing `restore`. Existing targets are backed up under `${XDG_STATE_HOME:-$HOME/.local/state}/linux-desktop/restore.*`. Protect those copies since they can contain local edits. This operation leaves checkout edits, generated theme outputs and the compiled engine alone. A running application may still notice changed files.

After an interrupted first installation, retry `./bootstrap.sh` with the same source and toolchain. If a target differs from the staged result, preserve the file and review the difference before continuing. An existing account without an installation marker should keep using targeted deployment.

From the checkout, review `git status --short`, `git diff` and `git diff --cached` before deploying. Check `chezmoi source-path` points to the intended source. For a linked Mango edit, run `./check.sh` and reload the compositor when ready; the target already points to the checkout. Use `./link-configs.sh` to repair or create links, and targeted `chezmoi --mode file apply` only for copied targets such as theme inputs. Do not run a global Chezmoi apply or enable global symlink mode. Keep generated files and runtime state out of commits. Stage reviewed sources explicitly. Commit and push manually. On another machine preserve local edits before a fast-forward pull, then repeat the checks and targeted deployment.

For an offline theme render and publication in a disposable home use `THEME_OFFLINE=1` with the newly built engine. This skips compositor IPC and terminal updates. It still writes the configured destinations, so isolate HOME and XDG_CONFIG_HOME first. Older builds may ignore this variable.

### Theme source limits

The engine reads a restricted TOML subset with up to 63 user entries across style and palette. Keep the existing style keys. Duplicate keys and palette overrides of style settings are rejected. Use quoted `#RRGGBB` colours, lowercase booleans, nonnegative integers (positive font sizes) and decimal opacity from 0 to 1. Names and font strings must be quoted and cannot contain embedded quotes, backslashes, control characters or `:{}#$`. Theme directory IDs accept ASCII letters, digits, underscores and hyphens. Wallpaper filenames may also contain dots. Use regular files and real directories for themes, templates and generated outputs.

Concurrent selections take a directory lock. Linux file exchanges retain the old outputs until all five replacements and the current selection succeed. On a reported publication failure the engine attempts rollback and reports failures. A crash or power loss can still interrupt this sequence. Inspect the generated files and reapply a known-good theme before restarting the graphical session.

### Everyday changes

- Change shortcuts and layout in `chezmoi/dot_config/mango/config.conf`. Validate with `mango -p -c "$PWD/chezmoi/dot_config/mango/config.conf"`. Apply only the edited targets. Super+R reloads Mango. Tap Super or press Alt+Space for applications. Ctrl+1–9 switches tags and Alt+1–9 moves the focused window.
- Change fonts, spacing and effects in `themes/style.toml` under dot_config. Each theme owns its palette and wallpaper. The thumbnail list is currently explicit in Quickshell. Deploy the changed sources and run `theme reload` in Mango. Use `theme apply pantheon` to return to the default.
- Keep a copy of known-good source files before edits. Restore those sources and reapply the same targets to roll back. Verify Quickshell reloaded the complete change with `quickshell log --tail 15 --no-color` and check both mmsg watchers. The VM loaded only the first component change during one multi-file apply.
- The engine generates mango/theme.conf, foot/theme.ini, starship.toml, hypr/hyprlock.conf, themes/active.json and themes/current. Mango reloads on apply. Quickshell watches active.json. Foot receives live palette updates, with font and geometry changes on new windows. Starship reads settings at the next prompt. Hyprlock uses the next launch. GTK3/GTK4, Qt6ct and Brave palette files are generated alongside the desktop; Yazi and Zed adapters remain opt-in. See [application theming](APP_THEMING.md) for activation and live-update limitations.

## Desktop interactions

| Shortcut | Action |
| --- | --- |
| Alt+Enter | Open Foot |
| Super+Shift+L | Lock with Hyprlock |
| Ctrl+1–9 / Alt+1–9 | Switch workspace / move the focused window |
| Super alone or Alt+Space | Search desktop entries by name, ID, generic name, keywords or description |
| Up, Down, Page Up, Page Down | Move the launcher selection |
| Enter or Escape | Activate the launcher selection or dismiss the launcher |
| Tab from launcher search | Focus the first power action |
| Left and Right in the power controls | Move between power actions |
| Shift+Tab from the first power action | Return to search |
| Super+Ctrl+S | Open system controls |
| Super+Ctrl+N | Open notifications and mark them read |
| Super+Ctrl+T | Open on the active theme. Arrow keys cycle, Enter applies and Escape cancels. |
| Tab, Shift+Tab and Space | Focus and activate menu buttons |
| Volume keys | Change output by 5 percentage points or toggle mute |

Edit the bindings in `chezmoi/dot_config/mango/config.conf`. Mouse-opened menus use the clicked screen. On multiple displays keyboard shortcuts request the pointer location from Mango. The launcher is centred and the other menus align with the right edge.

Use `app:` to restrict search to installed desktop entries, or `action:` for system controls, notifications, themes and the calendar. A blank query lists applications. Search results require Enter or a click to activate. The launcher dismisses on an outside click on its display. Log out, restart and shut down require confirmation with Cancel focused first. Sleep remains disabled pending VM recovery testing.

Use `workspace:` to see the current output's workspace numbers and activity, or `shortcut:` to search the main Mango configuration's keyboard bindings. Selecting a shortcut copies its chord. Enter `=` or `calc:` followed by arithmetic for a result you can copy. The calculator supports parentheses, decimals, unary signs and the operators `+`, `-`, `*`, `/` and `%`.

Click the panel clock or search `action: calendar` to open the calendar on today. Use the arrow keys to move by day or week, Page Up and Page Down to change months, and Home or the Today button to return to today. Escape or a click outside dismisses the calendar.

The panel shows a Tray button when no active StatusNotifier icons are available. Click it to see the tray status. App icons replace that button when they become active. Left-click or press Enter on an icon to activate it. Right-click or press Shift+F10 for its menu when available. Middle-click and scrolling are forwarded to the application.

The panel volume meter opens Audio and scroll adjusts output in 5-point steps. The network and Bluetooth indicators open their own sections. On narrow panels, use the volume indicator to open all three sections. Quick settings also links to Themes, Power and Notifications. The existing keyboard shortcuts still work.

Use the Audio slider or buttons for output volume, choose input or output if several devices are available, and toggle microphone mute. NetworkManager and BlueZ supply the radio states. Where adapters are available, quick settings can switch among saved Wi-Fi networks exposed by NetworkManager and connect or disconnect paired Bluetooth devices. Switching or disabling active Wi-Fi asks for confirmation. New credentials and Bluetooth pairing use the existing system tools.

Notifications show a short banner under the clock without moving keyboard focus. The Notifications centre has a manual Do Not Disturb toggle that survives Quickshell configuration reloads. Do Not Disturb, fullscreen and an open shell menu suppress banners while entries still go to history. A suppressed banner does not replay when the condition clears.

Notification history holds up to 30 entries in memory. Search matches the app, title and body. From search, use Up and Down to select a result, then Enter to focus its actions. Left and Right move between its actions. Actions are available while the sender's notification is live. Expired transient notifications disappear. Normal expired messages remain until dismissed, cleared or evicted. The count indicates unread messages.

The optional `./tests/C/notification-burst.sh` check uses `notify-send` on a private D-Bus session. It exercises the history limit, the latest banner and Do Not Disturb across a reload.

Set `effects.lock_blur_passes` in themes/style.toml to 2 to restore the previous lock blur, then deploy the file and run `theme reload`. This is independent of Mango blur. Lock startup and authentication require a separate approved console test.

## VM audit and priorities — 15 December 2026

KVM, 1280×800 Virtual-1, Mango 0.19.15, Quickshell 0.3.2, Qt 6.12.1, Foot 1.28.0, Hyprlock 0.9.8. NetworkManager connected, PipeWire and WirePlumber running, Bluetooth inactive. CUPS, SSH, firewalld, SDDM and desktop portals running. Root storage used 5.9 GiB of 63 GiB. Package inventory matched pacman. Initial Chezmoi status was clean. The Linux tree and parent .chezmoiroot were untracked.

1. Monitor Quickshell compatibility after Qt upgrades. Check portal registration warning. Keep Suspend absent until console recovery and SSH persistence are proven. Test lock latency only with approval and console recovery available. Hyprlock uses immediate rendering without fade. The wallpaper stays in place. The default lock blur is zero passes.
2. Verify physical shortcut forwarding, mouse chords, narrow layouts and multiple monitors. Test Wi-Fi and Bluetooth controls on suitable hardware. Avoid disconnecting SSH. Review the Nano editor default once a VM-side editor is chosen.
3. Measure frame latency, sustained idle use, GPU and fullscreen performance under controlled conditions. Quickshell PSS snapshots went from 416234 to 410772 KiB, excluding the two new mmsg watchers. The two-second process launch timer is gone. These samples cannot establish a net saving. Compare cold sessions before drawing conclusions.
4. Test the bootstrap on clean Arch, including repository availability, session startup, optional Bluetooth and audio routing. Test GTK and Qt adapters against installed applications. Keep independent editor settings separate. Physical deployment remains a separate decision.

## Dark appearance and link ownership

The system requests dark appearance through GTK settings and Mango login GSettings commands. The GTK settings portal exposes the preference to supporting applications. Application-specific themes and Qt platform styling may still need their own settings. No global GTK_THEME override or KDE stack is introduced.

Linked static files are edited in the checkout. Use Git to review or restore their content; bootstrap restore repairs missing links and backs up local copies but does not revert source edits. Git pulls can update live configuration, so validate before pulling into a running desktop and reload affected applications if their file watchers do not follow a replaced symlink target. Theme inputs are copied with Chezmoi because the C engine rejects symlinked inputs; apply changes to those inputs explicitly and run `theme reload`. Generated appearance and user data never belong in Git.

## Hardware and application integration

Middle click is left to applications; Alt+F retains fullscreen. The native Quickshell Display page uses `wlr-randr` on demand. It stages changes to mode, refresh, scale, rotation, enabled state and arrangement; apply runs a compositor dry run then starts a 15-second confirmation window. A detached one-shot rollback survives closing or reloading the shell. Keep changes stores the confirmed profile in `$XDG_STATE_HOME/linux-desktop/display.json` (default `~/.local/state/linux-desktop/display.json`), reapplied at Mango startup only on matching monitor identities. Remove that file from a TTY to disable automatic restoration. Adaptive sync is displayed when reported but is not edited by this version. No permanent display daemon or second GUI is required. Bluetooth requires the BlueZ service and actual hardware. Run `./audit-hardware.sh` from a local graphical session for a read-only inventory and idle CPU sample. The optional [Yazi module](../yazi/) opts into palette generation using a marker in its own configuration directory; the engine stages its output with the other appearance files. Yazi uses the named ANSI colors already updated live by the Foot integration; reopen existing instances once after deploying the updated template. Live rendering still requires verification.

## Component boundaries

Mango, Quickshell, Foot, Hyprlock and Starship are the selected v0.1 desktop components. The shared appearance inputs are `themes/style.toml` and each palette; the engine renders component-specific templates. Quickshell's `MangoState.qml` and `MangoWatch.qml` provide Mango state, with remaining `mmsg` calls in `shell.qml` for dispatch and pointer position. The launcher shortcut reader and the theme engine also have component-specific integration. A future compositor replacement needs equivalent workspace, focus, fullscreen, dispatch, shortcut and appearance integration; it does not require reinstalling Arch. Keep this working backend until a replacement is explicitly chosen and tested. Independent application settings and future theme adapters belong with their respective modules; do not overwrite application-owned configuration from the Linux bootstrap.

## Quickshell compatibility

The packaged Quickshell 0.3.2 was built with Qt 6.12.0. This VM runs a local 0.3.2 rebuild against Qt 6.12.1. Mango starts ~/.local/bin/quickshell explicitly because its login PATH omits ~/.local/bin. The launcher prefers /usr/bin/quickshell when compatible, falling back only to a matching local build of this release. The qs symlink uses the same launcher. Short-lived Mango IPC calls can still use the packaged CLI.

Check with `~/.local/bin/qs -Vv` and `~/.local/bin/qs --private-check-compat`. The compatibility flag is an internal interface in 0.3.2. Recheck it on upgrades. If both copies mismatch, the launcher uses the packaged executable and leaves the warning visible. With the optional build dependencies listed in `rebuild-quickshell.sh` installed, run that script as the desktop user to regenerate the local executable. It does not restart anything. Changes take effect at the next shell start. The binary belongs outside Git. Once the packaged copy matches, the local executable can be retired.

## Copy the last terminal commands

New interactive Zsh terminals capture completed command blocks with the existing util-linux `script` utility and Python standard library. This works independently of the emulator's scrollback API. Use `cl` for the last command and its terminal output, `cl 3` for the last three, or `cl a` for all completed commands in this session. Copy requests themselves are included in subsequent captures; c and clear reset the transcript. The configured Zsh prompt is expanded before each command and included in plain text. `cl --print 3` prints the same text if clipboard delivery is unavailable. Output is plain text; full-screen applications, terminal redraws, previous sessions, output before capture started and output redirected to files are not reconstructed.

Local graphical sessions can use wl-copy/xclip/xsel when available; remote/Zed sessions request clipboard writes via OSC 52. `CL_CLIPBOARD=local` or `CL_CLIPBOARD=osc52` overrides automatic selection. Terminal clipboard permissions and payload limits still apply; OSC 52 delivery is not acknowledged.

Capture adds one `script` process per interactive terminal and uses a private, session-specific directory under XDG_RUNTIME_DIR (or /tmp). It records visible output, including echoed commands and any secrets printed to the screen, but does not enable raw input logging. Normal session exit removes the transcript; abnormal termination may leave a private temporary directory until runtime cleanup. Large outputs can grow the transcript. Set `CL_DISABLE=1` in the environment **before** starting the terminal for sensitive sessions; starting a nested shell inside a captured terminal does not stop the outer recording. This is not a persistent shell history database, and the transcript is not tracked in Git. Open a fresh terminal after bootstrap; do not source the wrapper into an existing terminal with active jobs.
