# Rework progress

Source of truth: AGENTS.md, historical audit and the work committed here. Original reference: Eillcon/old_configs @ ee8b9f35564eeae23382913fedd5ae265db2cc58. Preserve that repository unchanged.

## Checkpoint: Stage 1 — resolver and manifest foundation

Status: static/host tests passed, not install-ready. No Stage 8.

- Migrated exact historical desktop/laptop/VM package selections into central linux/packages.toml (64/62/60 native and 3 AUR each, before dynamic packages).
- Historical Hyprland/Foot/Zsh/Zed/Yazi/Brave and additional apps are **candidate** choices, not newly assumed final choices; no kernel choice assumed. Existing base package inventory includes later feature candidates and must be classified before actual installation.
- Independent app modules retain capability and command metadata. Linux owns shell metadata and all package mappings; hardware owns profile overrides and monitor configuration. This checkpoint does not migrate actual application dotfiles yet.
- A02: incompatible role selection rejected; terminal execution expressed as argv and explicit terminal prefix. Real terminal launches and future integration consumers still unverified.
- A03: shared monitor fallback must be present and nonempty; test override and missing/empty fallback. Actual compositor acceptance still unverified.
- Additional checks: exact module/profile mapping coverage, conflicts, duplicate package declarations, selected role exclusion rejected (intentional change from old silently retaining active role), separate native/AUR sets, unknown kernels rejected.
- Test fixture uses exact historical package sets, roles and selected apps from the audited snapshot, not rewritten defaults. 19 tests passed; no skips, no package or system modifications. See audit/stage1-rework-tests.log.
- A34 partially addressed by central Linux package manifest and Linux shell ownership. Kernel policy, actual install and hardware detection remain pending.

## Next gate: Stage 2

Implement Chezmoi selected target ownership, preflight and recoverable apply/verify (A04/A10/A15/A32); use resolver role/argv results and keep the stage boundary. Verify real Chezmoi in clean disposable home with existing files, failure recovery and repeated apply before declaring deployment complete. Do not enable or install anything on user's primary machine. Later stages retain historical functionality as the reference, not as blanket selection approval. A01, A05–A09 and all remaining findings are open; see audit/issues.md. No Stage 8 before full acceptance.

## Checkpoint: Stage 2 — selected deployment and recovery

Status: implemented sandbox-only; **real Chezmoi gate blocked**, do not proceed to Stage 3 until verified. 38 tests discovered, 37 passed, one genuine Chezmoi integration test skipped (binary unavailable in audit host). Earlier Stage 1 tests still pass. Exact log: audit/stage2-rework-tests.log.

- A10 partially addressed: module-local deployment ownership, auto-discovery of selected modules, source/target validation and collision detection; no duplication of actual configuration sources. Real Chezmoi managed-path allowlist checked before apply. Three historical files copied exactly (Mise and two Yazi configs); deferred modules reported. Monitor, Foot, shell, theme and all Stage 7 desktop components stay deferred until complete dependencies/consumers are migrated. No Stage 8.
- A04 partially addressed: journal records existing bytes/modes, state and newly created target paths before running Chezmoi. Apply followed by Chezmoi verify and byte comparison; failed execution restores pre-apply files/state. Explicit recovery for interrupted process, private retained backups after changes, refusal of unapproved local overwrites. No claim of power-loss atomicity, ACL/xattr preservation or live rollback. Fault injection tests passed.
- A15 bounded: test homes only, documented standard home-relative paths and isolated Chezmoi XDG paths. No real-home XDG support yet.
- A32 partially addressed: nonblocking lock for apply/recover, temporary Chezmoi state; preview/verify read-only but not concurrency snapshots.
- Chezmoi source naming, managed, apply and verify usage cross-checked against official command reference. Real invocation untested here; no external package downloaded, no test-double result counted as genuine deployment.
- Stage 2 next action: on clean Arch VM run commands in linux/README.md with real Chezmoi. Run the actual integration test and commit evidence. Real home is deliberately refused, no system changes or application execution.

### Stage 2 VM acceptance — 2026-12-26

Callum supplied a screenshot of the Arch VM running the requested test suite: **Ran 38 tests, OK**, no skipped-test marker. This is user-provided runtime evidence, not an assistant-executed remote command. It confirms the genuine Chezmoi disposable-home integration test and all prior tests completed successfully, assuming the requested checkout/command was used. Full verbose VM output and exact machine package versions were not provided. Stage 2 sandbox gate accepted; real-home deployment and later stage integrations remain unverified.

## Stage 3 checkpoint — package planner and installer skeleton

User chose CachyOS main + CachyOS LTS fallback on plain Arch, with other selectable kernels and interest in optional RT-Bore-LTO. Central selection is now explicit; stock and RT alternatives mapped without enabling them. No boot default changed. Current host unit suite: 51 tests discovered, 50 passed, one genuine Chezmoi test skipped locally (the previous 38-case suite passed on user's VM). 13 new GPU/kernel plan cases. Bash syntax passes. No Pacman transaction or actual hardware execution on this host.

- A05 partially addressed: shell entry point bootstraps Python on explicitly confirmed apply; central selected kernel and headers consumed by installer. Mise package selected, no runtime selections yet. Bootloader, firmware/microcode and service setup remain pending.
- A06 addressed in static plan: VM detection required and physical NVIDIA passthrough rejected; physical profiles reject VM.
- A07 partially addressed: known RTX 4060 Ti only; DKMS across all selected/existing mapped kernel trees; prebuilt driver conflict fails closed, kernel/module version verification before and after AUR. Actual kernel boot and GPU testing pending.
- A12/A14 partially addressed: full native Pacman transaction, explicit reviewed AUR build, package checks, no force/no-confirm/no package removals. Repository availability, AUR trust and package closure still require VM.
- A13: multilib changes deliberately manual until validated. CachyOS repository setup deliberately blocked pending reviewed kernel-only trust and repo ordering, since full official setup may replace Arch packages/Pacman; do not claim fresh automated install complete.
- Next: verify dry-run on the VM, explicitly resolve signed CachyOS repo strategy and test actual package install, boot entry/initramfs and kernel boot before Stage 4. User's agreed kernel policy does not imply blanket authorization to replace package sources.

### Stage 3 repository provisioning checkpoint — 2026-12-26

User provided an Arch VM screenshot of the dry-run plan, showing the selected CachyOS kernel/header packages, missing AUR packages, multilib_ready=true, kernel_source_ready=false. The bottom of the output returned to the prompt; full test output and exit status were not shown. No actual package installation is evidenced.

- Implemented opt-in generic CachyOS repo append after Arch repos, explicit CachyOS kernel/keyring targets, upstream full signing-key fingerprint and package signature policy checks, stock multilib opt-in, validation of candidate repo set/order, atomic config replacement and private/original-mode backup. Repo trust is system-wide; not a strict package sandbox. Ordinary upgrades permitted; unqualified install usage excluded; source/version/dependency compatibility still unverified.
- Added nine repository-policy tests (60 total, 59 passed, one genuine Chezmoi integration skipped locally); no privileged commands executed by test suite. Official references recorded in linux/README.md. The opt-in flags are required for newly enabling repos, not for existing valid ones. Existing incompatible/custom setups fail closed.
- Actual apply next only in snapshotted VM. No stage migration or bootloader changes. Review output, AUR sources and any package transaction errors before reboot; don't reboot before kernel boot entries and initramfs are verified.

### Stage 3 VM repository verification and header dependency fix

VM screenshot confirmed the full fingerprint trust step and repository configuration succeeded (original config backup reported), the CachyOS package database downloaded, and Pacman reached dependency resolution. Transaction stopped at the unresolved `pahole>=1:1.32-2` requirement of `linux-cachyos-headers`; the user was instructed to decline skipping the package. No completed package transaction is evidenced.

Official package metadata on 2026-12-26: Arch extra pahole 1:1.32-1 (https://archlinux.org/packages/extra/x86_64/pahole/), CachyOS generic pahole 1:1.32-2 (https://packages.cachyos.org/package/cachyos/x86_64/pahole), generic CachyOS headers require >=1:1.32-2 (https://packages.cachyos.org/package/cachyos/x86_64/linux-cachyos-headers). The central main-kernel mapping now explicitly includes pahole, and the transaction requests cachyos/pahole only with main CachyOS headers. This intentionally uses the one confirmed alternate-source build dependency instead of enabling CachyOS precedence globally. Reassess the explicit override when Arch reaches the required version; actual compatibility and remaining transaction still require VM verification. New test confirms source qualification and stock-only plan remains unchanged. Local 61 tests, 60 passed, one real Chezmoi skip. No package changes by assistant.

### Stage 3 VM package verification — 2026-12-26

User-provided screenshot of `./linux/install.sh --profile vm --verify` showed `missing_native: []`, `missing_aur: []`, kernel_source_ready=true, virtual=true, and kernel module trees verified. `pacman -Q` showed linux-cachyos 7.3.9-1 and linux-cachyos-lts 6.18.68-1. This confirms package availability/installation and installed kernel module trees for the VM, not actual bootability. `sudo bootctl list` reported only the existing Arch Linux type #2 UKI at /boot/EFI/Linux/arch-linux.efi and firmware interface; neither CachyOS UKI was listed. The unprivileged /boot listing failed with permission denied. Do not reboot into unverified kernels or remove the existing Arch UKI. Next inspect /etc/mkinitcpio.d presets, /etc/kernel/cmdline, relevant EFI paths, mount/free space and boot manager layout before creating persistent new UKIs without replacing the existing working boot entry. No boot changes made. Reference: https://wiki.archlinux.org/title/UKI and https://wiki.archlinux.org/title/Kernel-install .

### Stage 3 UKI configuration checkpoint

User screenshot confirms /boot ESP has 917 MiB available, existing EFI/Linux contains arch-linux.efi, both CachyOS single-default presets point to conventional default_image files, the original Arch preset points to default_uki, and an existing /etc/kernel/cmdline contains the actual root configuration. Do not infer kernel image existence from preset paths.

Added a narrow VM-only boot configuration command with read-only preflight, Secure Boot disabled guard, ESP free-space check, preset backups/atomic replacement, distinct configs-linux-cachyos.efi and configs-linux-cachyos-lts.efi outputs, explicit existing command-line file, initial image and boot-entry checks, and original Arch UKI hash preservation. No default changes, bootloader replacement or reboot. 8 new transformation/failure tests; 69 total discovered, 68 passed, one genuine Chezmoi integration skipped on local host. Actual UKI generation and boot testing pending. Use a VM snapshot. Next run boot dry-run then apply if preflight succeeds, inspect verified entries, one-shot boot each kernel and only then select main as default.

### Stage 3 VM UKI generation verified — 2026-12-27

User screenshot shows successful mkinitcpio unified kernel image generation and inspection for linux-cachyos (7.3.9-1-cachyos) and linux-cachyos-lts (6.18.68-1-cachyos-lts), and the verifier reports all three systemd-boot entries: arch-linux.efi, configs-linux-cachyos.efi, configs-linux-cachyos-lts.efi. Preset backups were made. Since the verifier completed, original Arch UKI hash preservation was checked. This is user-provided runtime evidence of UKI generation/registration, not proof either new kernel boots. Next test each with bootctl set-oneshot, reboot, and report uname -r; keep the original default until both tests succeed.

### Stage 3 VM boot test report — 2026-12-27

After instructions to one-shot boot both CachyOS and CachyOS LTS, Callum reported "working". This is user-reported boot success; exact uname output and persistent default confirmation were not provided. The original Arch recovery entry was retained by the verified UKI generation. Next set the primary CachyOS entry as persistent default only if BOTH one-shot boot tests completed successfully; verify the running release and bootctl default after reboot. No laptop/physical GPU boot or fresh end-to-end system service/deployment acceptance is claimed.

### Stage 3 VM default acceptance — 2026-12-27

After one-shot tests and the instruction to set the main CachyOS entry as persistent default then reboot/verify, Callum responded "Yes". Accept user confirmation of the VM boot gate; exact post-reboot uname output is not independently supplied. Physical machine, services and end-to-end installer gates remain open.

## Stage 4 — terminal and application workflow checkpoint

- Migrated seven selected targets: Zsh startup + aliases under linux/components/zsh, Foot base config and original Starship prompt in apps, plus existing Mise and Yazi files. Original Style JSON supplies exact historical Foot font (JetBrainsMono Nerd Font Mono, size 10) and padding 10x10; no Stage 6 palette applied. No copied desktop assets. Impasto prompt retains its existing header and upstream GPL-3.0 license and attribution in apps/starship.
- Added explicit bounded module render mappings. Shell editor/terminal and activation flags derive from resolved roles/selection; no duplicate generated repository source or activation of unselected apps. Selected modules without implemented configs remain deferred. App config paths validated, TOML and Zsh syntax checked before Chezmoi writes.
- A25 partially addressed: pi now invokes pacman -Syu rather than -S; Yazi temporary cwd file uses Zsh always cleanup; local .zshrc.local unmanaged. GUI launcher/desktop environment variables remain Stage 5+, no login-shell switch automatic.
- Stage 2 sandbox behavior retained. New --home flag explicitly permits VM's real unprivileged account home only, with standard XDG paths; previous overwrite guards, backups, recoverable apply and exact inventory retained. User must run preview then apply. No real home changes in assistant environment. No unrelated configs or system services modified.
- 77 tests discovered, 75 passed, two skips for real Chezmoi and installed application group. Actual local Zsh startup/syntax and cwd wrapper (Yazi test double) passed. VM check should run all 77 without skips; Foot actual config validation, Starship prompt render, installed tool activation are included. No actual Wayland session yet. See audit/stage4-tests.log.
- Stage 4 gate: run tests, real-VM-home preview/apply/verify, start Zsh and confirm expected prompt/aliases, editor/terminal env, yazi cwd, optionally set login shell. Do not proceed to Stage 5 until passed. Mise runtimes unspecified; no tool versions invented. Actual visual theme and live GUI deferred.

### Stage 4 VM acceptance and theme design requirement — 2026-12-27

User screenshot showed successful real-home Chezmoi apply and verification with seven selected targets, then a running Zsh/Starship prompt. User confirmed the corrected role/alias check with "yes"; exact corrected terminal output not supplied. Accept the VM shell workflow checkpoint; graphical terminal fonts and Wayland application launching remain to be verified. Login-shell change is not independently evidenced.

User explicitly wants full-theme customization beyond colours, e.g. an 8-bit wallpaper paired with a pixel-art dock. Added requirement to AGENTS.md: explicit theme profiles including style tokens and opt-in per-component styling/variants, shared functional behavior, supported app adapters, and no assumption that image-derived palette automatically creates a style. Current Stage 4 style JSON is not yet a complete theme system. No theme implementation, dock or Stage 8 work performed in this change.

### Theme concept: industrial reactor control panel — 2026-12-27

User requested a nuclear-reactor-control-panel-inspired theme with metallic styling and warning-yellow colours. Proposed visual direction: brushed-metal/slate chassis, recessed dark instrument surfaces, industrial amber/yellow highlights, high-contrast black labels, restrained red for actual alerts, clear indicator lamps and gauge-inspired status widgets, mechanical-looking controls and optional hazard-stripe accents. These are aesthetic references for ordinary desktop controls, not a real facility interface or operational simulation. Theme should remain an optional visual profile independent of underlying actions, wallpaper choice and other themes. Capture for Stage 6 theme design / Stage 7 component adapters; no implementation or asset selection yet.


## Stage 5 — native Hyprland checkpoint (2026-12-27)

Status: implemented; real VM compositor gate **pending**. Stages 1–4 VM evidence retained above.

- Restored audited Hyprland 0.57 modules and 82 native shortcut IDs: ten persistent workspaces, dwindle/master/scrolling layout cycle, directional focus without wrap, move/resize, floating/fullscreen, scratchpad/minimize/restore, monitor shortcuts and media controls. Native behavior is retained rather than redesigned. Shell actions/context descriptions are reserved in linux/shortcuts.json; no Stage 7 Quickshell config or autostart is loaded.
- A01 partially addressed: strict required native-ID contract, valid layout cycle, supported key token validation, modifier alias normalization/duplicate chord and duplicate JSON key rejection; context descriptions retained but not executable. Key token whitelist is intentionally bounded, not every possible XKB keysym.
- A02/A03/A10 partially addressed: compositor-owned manifest with bounded generated target mapping; programs use the actual resolved launch argv and explicit editor/terminal environment; monitor source selected by hardware profile, regular nonempty shared fallback. No generated duplicate role configuration checked into Git. Actual device/launch behavior requires VM.
- The compositor's baseline uses the exact retained F40 colour tokens and existing shared style JSON to render appearance.lua; no personal wallpaper/assets copied or theme selector implemented. This small dependency supports Stage 5 only; full theme profiles (including 8-bit and industrial) stay Stage 6/7.
- Real Chezmoi runner invokes the installed Hyprland config verifier against the complete staged Lua config before apply, and fails closed on error. Verified argument parsing and nonzero error behavior in upstream v0.57.0 src/main.cpp, and config-relative module resolution in src/config/lua/ConfigManager.cpp. No actual compositor binary here. No service activation, SDDM, lock screen, auto-login, wallpaper or reboot.
- 81 tests discovered; 79 passed, two skipped (genuine Chezmoi/Hyprland integration; installed Stage 4 programs). Actual Lua 5.4 syntax checks across the generated VM tree and dispatcher-mock assertions passed, not a real Hyprland session. All previous local tests still pass. Exact log: audit/stage5-tests.log.
- VM acceptance: run check, preview/apply/verify, start-hyprland from TTY, confirm Foot, Yazi, workspace switching, layout cycle, graceful close and hyprctl configerrors/monitors. Physical multi-monitor behavior, brightness/audio hardware, portal functionality, compositor performance and live reload unverified. Do not progress to Stage 6 until the VM gate is accepted.


### Stage 5 VM evidence — 2026-12-27

User screenshots show 81 tests ran successfully with no skip marker (including real Chezmoi/Hyprland verification and installed workflow). Real-home apply and verify reported 23 selected targets, Brave and Zed configs deferred, and Hyprland's offline config parser returned `config ok`; offline IPC socket bind warning appeared both times. A subsequent graphical terminal screenshot shows `hyprctl configerrors` completed with no printed errors, consistent with a running compositor and successful live IPC. This demonstrates the initial session/terminal/configuration gate; it is user-provided evidence, not assistant-executed VM commands. Native application launches, workspaces/layout cycle and actual monitor resolution still need explicit user confirmation. No Stage 6 implementation yet.


### Stage 5 VM acceptance — 2026-12-27

Following the explicit final checklist (Super+E Yazi, Super+B Brave, Super+1/2 workspace selection, Super+Shift+Tab layout cycling, Alt+Q close), Callum confirmed "All work". Together with the earlier screenshots, accept the VM native compositor checkpoint. Exact monitor resolution, physical multi-monitor operations, hardware brightness/audio, and performance were not independently evidenced.

## Stage 6 — shared appearance checkpoint (2026-12-27)

Status: implemented; real VM theme/appearance gate pending.

- Restored the three original F40/ISS/Pantheon fixed palette and wallpaper bytes. Confirmed all three binary Git blob hashes match the pinned old_configs snapshot. Original authors/licensing not recorded; A28 remains open, no new license asserted. Initial F40/fixed preserved, no speculative desktop shell components.
- A16/A17 partially addressed: strict palette/profile keys, duplicate JSON key rejection, typed and realistically bounded style tokens, safe IDs/regular sources, full WebP decoding via ImageMagick (per-file size/resource/time limits), opaque background/surface/hover/accent/semantic colour contrast checks. Wallpaper palette extraction uses selected image, deterministic in the tested ImageMagick build; transparency, actual syntax rendering, other versions and performance on physical hardware not verified. Decode validation cache is bounded and process-local.
- Theme JSON can define default wallpaper, override geometry/fonts/effects/motion and explicit component variants plus component-level style/colour tokens. Active schema retains original theme/name/paletteMode/wallpaper/style/colors and adds wallpaperId/components. Native action and application-role sources independent. Example future pixel dock/panel contract documented; reactor and pixel-art actual QML/asset styling not implemented. User has not selected new wallpaper assets for these profiles. Real component variants deferred to Stage 7/8; existing app adapter variant restricted to default. 
- A04/A10/A15/A32 extended: appearance-owned manifest, automatically discovered validated bundled wallpapers, app-local Foot/Yazi/Zed adapters scoped to selected apps, persistent theme/palette/wallpaper in the same journaled state, preview/verify no choice changes. Optional independent wallpaper override retained across theme switches or reset with --wallpaper default. No Zed settings overwrite; select Personal Desktop manually. Starship inherits ANSI. GTK/Qt and native application theme limitations remain A26/A37, not claimed done.
- A18 partially addressed: Bash wallpaper helper shared by login and explicit live apply, private per-display flock, bounded readiness + command timeouts, daemon reuse, failed-start diagnostic log. No helper daemon or additional services. Script runs through Bash as an ordinary managed file; no Chezmoi script attributes. Subsequent live reload and wallpaper refresh follow successful file apply; failure reports files committed, does not claim runtime rollback. Hyprland staged verification uses private runtime directory to avoid live IPC collision. Actual daemon startup/reuse and visual appearance require VM.
- 92 tests discovered, 89 passed, three skipped locally (genuine Chezmoi/Hyprland disposable-home checks including theme switching; installed application checks). All previous local tests pass. Real ImageMagick decoding and fixed/extracted palette checks passed; real Lua syntax/mock bindings retained. Transactional theme-switch/fault recovery, independent override, selected-only app targets, component metadata, mock live refresh and real Bash with mocked awww ready/failure tests passed. Exact log audit/stage6-tests.log.
- Next gate: on existing Arch VM run test suite, real-home apply/verify, check awww query and hyprctl configerrors, switch ISS/Pantheon and wallpaper/fixed modes, confirm new Foot and Yazi appearance and select Personal Desktop in Zed. Do not proceed to Stage 7 until accepted. SDDM, GUI theme picker, panel/dock/island, Stage 8 and physical machine acceptance remain deferred.


### Stage 6 VM test-suite evidence — 2026-12-27

User supplied complete test output for checkout 5b456fe: 92 tests ran in 2.940s, OK, no skips. The 11 offline Hyprland IPC socket-2 bind diagnostics each accompanied a successful `config ok` result; the real Chezmoi/Hyprland disposable-home theme-switch and base integration tests passed. These diagnostics do not demonstrate a failure of the live compositor, nor do passing tests prove live wallpaper rendering. The log ends after check.sh, before real-home apply/verify. No code change required by this test result; actual live appearance gate still pending.

### Stage 6 VM visual feedback and Foot blur fix — 2026-12-27

Callum confirmed appearance deployment/switching in response to the previous instructions, but reported missing blur and inaccessible dark mode. This is user-reported runtime feedback; exact visuals and palette switch output are not independently supplied. Hyprland 0.56+ supports ext-background-effect-v1; Foot's client-side blur request defaults to no. The generated theme previously set alpha but omitted this request. The adapter now renders blur=yes only if the Foot and compositor theme blur flags are enabled and Foot is translucent; otherwise blur=no. References: https://man.archlinux.org/man/extra/foot/foot.ini.5.en (colors-dark blur), https://github.com/hyprwm/Hyprland/discussions/15524 (matching regression/behavior). Local suite: 93 discovered, 90 passed, three skipped without installed desktop applications; regression tests cover all fixed palettes and shared/component flags and opaque Foot. Actual visual blur still requires reopening Foot and confirming on the VM. Dark/light accessibility (graphical toggle) and system-wide GTK/Qt/portal appearance are separate from the original Stage 6 palette foundation; record requirement for later interface/application integration, do not advance or invent a light palette here. Stage 6 visual gate remains open.

The first blur regression fixture omitted a default wallpaper and therefore failed validation (not an adapter failure). Corrected fixture to use F40; reran all 93 tests: 90 passed, three genuine desktop integration skips. The final corrected log supersedes the intermediate failed fixture log.

### Stage 6 glass refraction — 2026-12-27

Callum confirmed the Foot blur fix worked but noted no refraction. The audited baseline had regular Kawase blur and no refraction controls. Added bounded shared visual tokens for acrylic/Kawase variant, refraction, clarity, edge width and chromatic aberration; the default glass styling now uses native acrylic at 16 px displacement, clarity 0.65, bulb 32 px and aberration 0.015. These tuning values are new provisional defaults, not historical or approved exact visual values. Per-theme/Hyprland overrides may select conventional cheaper Kawase or disable blur. Reference: https://wiki.hypr.land/0.57.0/configuring/core/config-options/#acrylic . No new package, daemon, shell surface or workspace/binding changes; acrylic can raise GPU cost, not yet measured. 94 tests, 91 passed, three installed-program/desktop integration skips; generated tokens/ranges/override tests and execution of actual look.lua with a mocked compositor confirm option wiring. Real compositor config acceptance and visual refraction await VM. See audit/stage6-refraction-tests.log. Stage 7 still deferred.

### Refraction trial reverted — 2026-12-27

Callum found the native acrylic trial visually unlike the intended Impasto appearance and explicitly requested undo. Reverted all refraction-related configuration, schema, docs and test changes to the prior successful Foot-blur checkpoint 3f8162ea3afc85e072289e1b795b994eef4f9bfe. Retained the original successful conventional blur, theme switching, wallpaper and application adapters. The trial audit log remains historical only. Local rollback suite: 93 tests, 90 passed, three installed desktop integration skips. Do not apply speculative refraction values again; preserve intended visual reference and revisit only when actual relevant shell surface and reference settings can be verified. Stage 6 VM refraction trial rejected, conventional blur restored; confirm real-home sync and appearance before advancing.


## Stage 7 — Quickshell foundation checkpoint (2026-12-27)

User requested next after reverting the rejected refraction approximation. Stage 6 VM test suite passed and user confirmed the conventional Foot blur fix worked; user explicitly rejected acrylic refraction, now reverted. Proceed at user's direction; no claim of independent final screenshot after rollback. Keep the original visual reference for later surface-specific verification; no speculative refraction change.

Status: Stage 7 implemented, **actual VM Quickshell gate pending**. This is the historical foundation only, not the production panel/dock/island or full Impasto appearance.

- Restored all 26 nonempty historical reusable components and implemented core singletons, named personal shell with invisible idle state, lazy on-demand preview, layout/terminal/theme/profile/revision status and simple close/toggle IPC. Explicit deploy manifest plus generated Settings.qml and path-filtered lifecycle helper; zero-byte placeholders/future directories excluded. A10/A36 partially addressed; exact target inventory regression test.
- A02/A30 partially addressed: generated Settings singleton carries resolved appearance/roles/apps/shortcuts and authoritative launch argv, including explicit terminal prefixes; source settings data not duplicated. Deterministic content revision covers generated data and shell files; Style/Theme expose future component overrides, no actual pixel/industrial variants rendered. Real reload test planned.
- A09 partially addressed: Hyprland startup event runs path-specific idempotent helper; live real-home sync starts/verifies same shell after committed deployment, compares revision, waits for watcher then restarts only the identified personal config if stale. Private runtime lock and qs -n prevent duplicate starts. Shutdown event requests scoped stop. No supervisor, global pkill or unrelated shell changes. Actual start/reuse/reload/logout need VM. Failure after file transaction is reported, not described as rolled back.
- A22/A23/A24 partially addressed: single first-screen bounded preview, no reserved work area, scroll and flow wrapping; explicit close/Escape/IPC, canvas repaint on resize and nonfinite sample handling, checkable exclusive tabs, logical slider fill mirrored for RTL. These are bounded robustness changes to retained components, not redesign. Real rendering, input/accessibility, resize/narrow screens, multiscreen placement, performance and glyph coverage still unverified. First-screen placement is provisional for this preview only.
- A08: test actual live Wayland Quickshell when installed: isolated temporary path launches own foreground process, polls status, opens/closes lazy preview twice, replaces generated theme data, verifies new revision/ISS, reopens and terminates child process; fails on known QML errors. No broad kill commands. This test is skipped on local host, which has no usable Qt6 QML runner or Quickshell. Local suite 98 tests, 94 passed, four real runtime skips (three prior desktop integrations plus real Wayland Quickshell smoke). Selected target, revision/role data and simulated process reuse tests passed. See audit/stage7-tests.log. Static/IPC mocks are not evidence of actual QML rendering.
- VM gate: in Foot inside live Hyprland run full check, apply/verify, status then togglePreview, visually test both tabs, filter, popup, slider/toggle, focus/Escape and repeat close/reopen. Switch theme with preview open, confirm revision and visual palette, check login/logout exactly one named shell. No new production shortcuts, Stage 8, GTK/Qt dark mode control, panel/dock/island, lock or autologin implemented. Resolve all runtime failures before advancing.

### Stage 7 VM failure and lifecycle correction — 2026-12-27

User screenshot of 78eca61: 98 tests ran in 19.897s, one failure, no skips. Actual isolated Quickshell loaded and opened preview, but the atomic Settings.qml change left the IPC revision/theme at F40 rather than ISS. The screenshot also shows a Qt 6.12.0 build versus installed Qt 6.12.1 warning and Mesa EGL DRI2 warnings. Neither warning has been proven to cause the stale revision; Qt package compatibility and actual rendering remain separately open.

Replace reliance on file watcher reload with an explicit path-scoped, revision-checked restart after the committed deployment. Disable automatic file watching to prevent partial reload mid-transaction. Unchanged revision is reused, changed revision stops only the selected config before starting; locks are per config path. The isolated real test now exercises the production helper, verifies revision and theme after restart, reopens the preview and verifies scoped IPC cleanup. A revision change closes the transient preview rather than preserving its state. No new visual changes, packages or Stage 8 implementation. Local suite rerun: 98 tests, 94 passed and four actual installed/Wayland integration skips; mock tests cover restart and reuse. See audit/stage7-reload-fix.log. Actual corrected test and full VM gates still pending; do not claim Stage 7 accepted. Resolve the Qt package ABI warning separately using matching packaged builds, not a partial upgrade or arbitrary downgrade.

### Stage 7 corrected VM suite — 2026-12-27

Callum reported "all works" after being asked to pull 1c6ae6a and run `./linux/check.sh --require-chezmoi` inside the VM. Record the corrected suite as user-reported successful; exact count, skips and warning output were not supplied. Next gate is real-home apply/verify, interactive preview inspection, theme switching and session lifecycle. Qt build-version warning status is still unconfirmed. No Stage 8 changes.

### Stage 7 preview layout feedback — 2026-12-27

Callum supplied screenshots and a 19.7-second recording of actual VM preview interaction: tabs, filter and slider respond. User disliked uneven shortcut/app alignment and graph scaling. Static inspection confirmed combined shortcut/command text, graph fixed 140px width, spectrum fixed 3px bars, and only one sample in each tied to the slider. Separate shortcut and right-aligned command columns; use equal-height artwork and visualizer cards, size the graph and spectrum to that card, inset chart edges, scale all normalized demo samples with slider, and calculate bars from available width. This is a bounded demonstration layout correction; not a real audio service, new theme or production surface. Local suite: 98 tests, 94 passed, four runtime skips (audit/stage7-preview-layout.log). Qt QML linter executable unavailable (wrapper points to missing Qt5 binary); actual appearance and revised QML rendering require VM verification. Qt package warning and logout/login gate still open. No Stage 8 work.

### Stage 7 popup alignment follow-up — 2026-12-27

Callum reported application names still appear on the left on click. Click opens a distinct row popup whose default position was not changed by the previous right-aligned list layout. Explicitly anchor that popup below the clicked row's right edge, bound its width, and right-align its content. No global popup or application behavior changes. Local 98 tests: 94 passed, four runtime skips; see audit/stage7-popup-align.log. VM popup positioning remains to verify.

### Stage 7 remove redundant shortcut popup — 2026-12-27

Callum clarified he does not want the clicked application-name popup at all. Removed the preview's redundant popup and made the shortcut reference rows non-interactive, retaining right-aligned commands and filtering. Retain the reusable Popup component for other future uses; no changes to application launch bindings. Local suite 98 tests: 94 passed, four runtime skips; see audit/stage7-no-shortcut-popup.log. Actual VM verification pending.

### Stage 7 live deployment and Qt warning — 2026-12-27

VM screenshot shows real-home apply with ISS then F40, both Hyprland config parse results `config ok` and the personal shell revision change restarting the specific instance, followed by configuration loaded. The Qt build mismatch remains: Quickshell 0.3.2-1 built against Qt 6.12.0, while installed Qt libraries report 6.12.1. Mesa DRI2 warnings also remain. This proves successful observed config parsing and restart, not visual palette verification or ABI compatibility. Check available repository build before package changes; logout/login and actual visual confirmation still pending. Stage 8 not started.

### Stage 7 VM reboot/startup checkpoint — 2026-12-27

After reboot Callum supplied `qs ipc -c personal call desktop status` with F40, vm profile, foot terminal, a valid revision and `preview:false, previewReady:false`. `qs list --all` showed exactly one instance, PID 783, config path `/home/eillcon/.config/quickshell/personal/shell.qml`, Wayland connection. This verifies automatic startup and single-instance idle state on the VM after reboot. It does not independently establish logout-only cleanup or post-upgrade Qt ABI compatibility; no evidence that the Qt warning is resolved. Latest stage7 code passed 94 local tests with four runtime skips; earlier corrected VM suite reported successful. User inspected the actual preview and requested removal of the shortcut popup; no explicit post-removal visual acceptance supplied. Functional foundation checkpoint reached, with remaining caveats recorded; do not claim physical hardware/clean-install acceptance. Original pinned README explicitly says panel and island come in Stage 8; scope next stage to those surfaces with design decisions verified against user's reference, no unrelated features or speculative styling.

Clarification from Callum: after reboot he manually launched Hyprland. The single Quickshell instance therefore verifies automatic startup on **Hyprland session start**, not graphical login or automatic compositor startup from boot. This matches the staged design (display manager/login configuration explicitly deferred); no change is required for Stage 7. Future display-manager work must verify graphical login separately.

## Stage 8A — resting panel and island, 2026-12-27

Callum requested next. Original pinned README explicitly places panel and island in Stage 8. Recovered saved user profile from old_configs experimental/impasto-migration ec33d2d1b73559b5d3ae8029fcd422f1e9b4b5a2, snapshot/home/.local/state/quickshell/settings.json: 24 px height, grouped capsules, side margin 3, margin 0, bar everywhere, workspace dots, 10 workspaces, tray then workspaces, right notifications/split/network/Bluetooth/volume, attached island, HH:mm plus date, no seconds, dock disabled. Reference theme/Theme.qml lines 64–66 (0.60 bar opacity), 319–329 (8 px capsule spacing, reserve height), 472 (6 px notch radius), 563–565 (11/13 px clock fonts), services/ModuleService.qml lines 69–70 and 429–431 (240 px resting width), bar/modules/ClockModule.qml (date format). Existing saved compositor overrides are evidence only, not reapplied; Stage 1–7 baseline unchanged outside the panel blur rule and render data. No speculative refraction replacement and no claim of exact visual reproduction.

Implemented a bounded, single 24 px reserved top layer per screen, independent absolute centred attached clock/date island, real numbered workspace dots derived from native shortcut IDs and actual Hyprland workspace state, tray items and real PipeWire volume readout/mute. No fake status, polling subprocesses, global shortcut changes or extra packages. Central panel.json validated and included in Settings/revision; normal theme color and custom panel/island opacity/radius/font overrides. One shared layer means panel blur disabled if either component or compositor opts out. Tray overflow hidden on narrow screens, no overflow picker yet. Mouse workspace routing and menu anchoring require real VM and later multiscreen tests. No notification/split/network/Bluetooth, island activities/expansion, control centre, dock, login or refraction implemented yet. This is first slice, not full Stage 8.

Local tests: 99 discovered, 95 passed, four installed/Wayland integration skips; includes new panel profile validation and revision test, explicit target inventory, earlier lifecycle mock and hidden no-reservation/no-tray isolated QML construction checks (live skip here). See audit/stage8a-tests.log. Official Quickshell 0.3.2 API references: https://quickshell.org/docs/v0.3.2/types/Quickshell/Variants/ ; https://quickshell.org/docs/v0.3.2/types/Quickshell/PanelWindow/ ; https://quickshell.org/docs/v0.3.2/types/Quickshell.Hyprland/HyprlandWorkspace/ ; https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.SystemTray/SystemTrayItem/ ; https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Pipewire/PwObjectTracker/ . Actual rendering, AV/tray/mouse, layer sizing and resource cost not verified. VM Qt warning still open. Gate: run full check in live VM before actual apply; then verify panel/status and screenshot, switch workspaces by key/mouse, check volume, theme and window reservation. Only then continue Stage 8. Old repository untouched.

### Stage 8A grouped geometry correction — 2026-12-27

Callum reported the side groups are not close to the island. The original saved barStyle is grouped; Bar.qml:1106–1109 and 1130–1133 explicitly place the groups at islandLeft - capsuleSpacing - leftZone.width and islandRight + capsuleSpacing. The previous edge anchoring incorrectly implemented spread placement. Corrected the group positions and source-derived side y=3, height=21, active workspace width 22, dots 6, slots 8, workspace padding 20, tray geometry, and accent/occupied states. See audit/stage8-layout-reference.md for provenance and remaining differences. IPC status exposes actual QML item coordinates, and live isolated test checks centre, both 8px gaps and side geometry (not merely source text). Test uses logical screen width while hidden, to avoid altering the production bar. Local suite 99 tests, 95 passed, four real integration skips; audit/stage8-grouped-layout.log. Actual revised geometry has not yet run in the VM. Remaining right modules, activity surfaces, refraction and tray behaviour still not equivalent; do not advance until grouped layout is confirmed. No unrelated changes or old repo modifications.

### Stage 8A VM grouped layout verification — 2026-12-27

Callum supplied screenshot of the corrected grouped arrangement. Terminal shows 99 tests in 5.882s, OK, no skips shown, real-home apply config ok and revision-checked shell restart/configuration loaded. The screenshot shows workspace capsule immediately left of the centred island and volume immediately right, rather than screen-edge anchors; consistent with the 8 px gap assertions in the VM suite. The geometry correction is verified on the displayed VM. Qt 6.12.0 versus runtime Qt 6.12.1 warning and Mesa EGL warnings remain visible. No user confirmation of exact glass/refraction or full right module layout, and no tray items or multiscreen validation. Continue only within Stage 8: remaining actual right status modules and island expansion, using exact saved reference layout, not invented placement.

### Quickshell Qt rebuild — 2026-12-27

VM official quickshell 0.3.2-1 was built against Qt 6.12.0 while runtime libraries were 6.12.1. Full update did not resolve warning. User explicitly requested local rebuild. Official Arch packaging checkout 341378a (tag 0.3.2-1) downloaded archive whose SHA-256 was fb54ea8df1009e1b30b8b772b6b01216ca52189c625f448cc4db4ddb1dae7fcd instead of expected f14115a73c9fff6aa6399f924b632e88c3ce2cead2657f814a7825341f35baad; alternate upstream archive route also failed. No checks bypassed. Official upstream mirror's GitHub API reports verified signed v0.3.2 tag 8e2bb761d3e994fc04359c55dec269b747654b6a, commit 4f508be500dea6e5732cc3d50382a0048b17e7b1; user confirmed cloned commit matches. Instructed to generate git archive from that commit, change only local PKGBUILD checksum to regenerated archive hash and verify/build with makepkg. After reported completion and reboot, supplied personal log shows configuration loaded and no Qt build mismatch or previous EGL warning in displayed output. New separate Qt QPA portal registration warning: Connection already associated with an application ID. Not evidence of failure to load config, nor proof portal functions work. Full post-rebuild VM test still pending. Local rebuild is a one-off exception, not installer dependency, and no package recipe changed in configs; prefer official signed matching package when available.

### Stage 8B — original connectivity capsule, 2026-12-27

Callum reported all post-rebuild tests ran; exact output/count was not provided this time. Previous VM full 99-test suite and grouped geometry were shown successful. Proceed with right connectivity group, without altering already verified island positions. Saved Impasto barRight is notifications, split, network, bluetooth, volume. BarZone.qml separates the first capsule and groups network/Bluetooth/volume in the second; ChipFace.qml specifies icon and always-visible figure with 8 px shared/11 px alone padding, 5 px spacing and 11 px glyph/figure for the 24 px bar, group padding 4. Implemented these dimensions and the original glyphs in one shared connectivity capsule; unknown/unavailable states are real, Bluetooth absent adapter and unavailable volume are omitted as original ModuleService.has. NetworkManager, Bluetooth and PipeWire data read via native QML APIs, no polling processes, no extra dependencies. Corrected historical NetworkService's DeviceType.Ethernet to documented DeviceType.Wired (https://quickshell.org/docs/v0.3.2/types/Quickshell.Networking/DeviceType/). Bluetooth name uses advertised device name, avoiding MAC fallback; limited width elides figures. Network/BT are read-only until real controls; volume retains previous mute click. Notification capsule deferred until a real notification display/history is implemented; do not register a daemon that consumes notifications silently. IPC reports ordered module IDs and connection kind without SSIDs/device names. Live isolated suite preserves grouped assertions, checks order and, if nmcli reports connected ethernet/Wi-Fi, matches link kind. Local suite 99 tests, 95 passes, four installed/Wayland skips (audit/stage8b-tests.log). Actual revised runtime and visual appearance still require VM. No panel expansion, notification ownership, new shortcuts or refraction. Old repo unchanged.

### Stage 8B VM visual checkpoint — 2026-12-27

Callum provided a cropped screenshot of the top bar after the connectivity change: active workspace mark, centered attached date/time island and the adjoining shared right capsule showing Wired and 48% volume. This is direct visual evidence that the grouped connectivity capsule renders and wired/volume indicators are populated; Bluetooth not shown (adapter availability not independently checked). No test transcript in this screenshot; no observed Bluetooth connection or volume/mute interaction or multi-monitor behavior. Notification capsule still not implemented. Exact Impasto optical refraction and expanded island remain pending.

### Stage 8 user geometry adjustment — 2026-12-27

Callum explicitly requested 5 px corner radii and slightly larger gaps. Set side capsule and attached island lower corner/fillet radius to 5 px; the attached top edge remains square. Chose 10 px between-capsule spacing (up from 8) as a small provisional adjustment; separate clockSpacing retains 8 px. Workspace slot spacing, window gaps, component logic, center and heights unchanged; theme component radius overrides remain supported. These new user preferences supersede historical Impasto geometry for those tokens only. Updated live isolated test expected measured 10 px gaps and 5 px radii, source validation and README. Local suite 99 tests, 95 passed, four real integrations skipped (audit/stage8-radius-gap.log). Actual revised visual geometry not yet tested on VM. No notification implementation or unrelated changes.

### Stage 8 window geometry correction — 2026-12-27

Callum clarified that the 5 px rounding and slightly larger gaps refer to windows, not the panel. Restored all six panel-related files byte-for-byte to 03329fdb (including tests and documentation), superseding the preceding panel adjustment. Hyprland now uses an independent windowRadius token (5 px); gapInner and gapOuter are 3 and 5 px, matching the saved personal compositor gap settings in the old Impasto snapshot. The shared UI radius remains 2 px. Theme and Hyprland component overrides retain control of window geometry. Added generated-token and independent override regression coverage, and exercised the actual Lua look configuration with a mocked compositor API. Local suite: 100 tests, 96 passed, four real integrations skipped (audit/stage8-window-geometry.log). Live VM rendering still requires confirmation. No other Stage 8 features advanced; old_configs unchanged.

## Approved appearance roadmap — preset inheritance and GUI

Callum approved user-created presets and themes derived from them. Preserve a single configuration pipeline: schema/defaults → named preset → named theme overrides → resolved active appearance → existing Hyprland, Quickshell and app adapters. Preset edits propagate to inheriting themes except explicit overrides; reset removes an override. Keep window geometry independent of shell geometry. Expose supported geometry, layout, effects, panel/island/widget settings, colours, typography, wallpaper and application styling; behaviour settings remain separate where appropriate. Refraction only where genuinely supported. GUI must support create/duplicate/rename/delete, inheritance selection, per-setting reset, preview/cancel, validated save/apply and portable Git-backed source files; do not edit generated outputs or silently commit/push. Preserve existing F40/ISS/Pantheon appearance during migration. Reuse existing renderer and transactional deployment, no second daemon or parallel theme engine. Test inheritance, override/reset, invalid values, migration, rollback and actual VM rendering. GUI can follow the backend; new appearance features must use configurable tokens rather than hardcoded styling.

### Next gate — Stage 8C: appearance preset foundation

Before further visual components, inspect current appearance generator, schema/validation, component profiles and selection persistence. Implement backwards-compatible preset inheritance and independent theme overrides, with regression tests proving unchanged current appearance. Then resume remaining Stage 8 notification capsule and island expansion against the pinned Impasto reference. Full settings GUI follows the functional backend. Stage 8C is planned, not implemented or verified by this entry.

### Stage 8C first slice — preset resolver

Added named style/component presets with default minimal profile, explicit theme references and backwards-compatible implicit minimal fallback. Existing resolved output shape retained; theme/component token merge and validation reuse the current resolver. Added regression tests for inheritance, reset and invalid references. Panel geometry profile, palette/wallpaper inheritance, GUI editing and full migration remain pending. Tests authored but not executed in this session; VM gate required before acceptance. No old repository changes.

### Stage 8C second slice

Owner confirmed previous VM gate completed. Added inherited palette, wallpaper and panel geometry with theme overrides and existing independent wallpaper selection. Panel validation moved into shared resolver; generated Settings consumes resolved panel. Existing panel.json remains baseline. New regression test authored; execution and VM appearance confirmation pending. GUI and remaining component-specific geometry still deferred.

### Stage 8D initial notification prototype

Referenced pinned Impasto NotificationService, NotificationsModule and NotificationLayer. Added session-only bounded notification history, DND, dismissal, action buttons, timeout, centered bounded popup and separate bell capsule before connectivity. Test mode does not register notification server. This is not full Impasto parity: no persistent history, images, animated island morph, per-app rules or multi-output focus selection yet. QML runtime and layout tests not executed; VM gate pending. Do not mark stage complete.

Stage 8D VM gate: owner reported 102 tests, four failures (three stale inventory assertions and one obsolete island-to-connectivity gap assertion). Updated exact inventory and exposed measured bell geometry; live test now checks both 8 px gaps. Retest pending; notification delivery not yet verified.

Stage 8D retest: 101/102 passed; live QML reported undefined notices. Fixed shadowed service ID in shell.qml (notices: notices was self-referential). Deployment had been blocked by failing tests; notification delivery remains pending.

## Noctalia experimental branch — Umbriel fresh VM

Replace the fresh Hyprland trial with Umbriel v1.1.0 + Noctalia v5.8.0, both official Arch Extra packages. No production deployment or legacy shell preview change. The central trial manifest selects Umbriel and its portal; the fresh launcher detects a connected VM output, requires the audited versions, validates both generated configs, and launches from a TTY. Theme source remains the existing resolver, now accepting explicit Umbriel component overrides, and the existing Foot templates are reused. Central shortcut registry feeds the native action adapter (95 chords); Dwindle default and four-mode cycling, ten fixed named workspaces on the VM output. See linux/noctalia/README.md for exact commands, differences and acceptance checks.

Exact tagged source reviewed for layout/appearance/window and layer rules, shortcut grammar, IPC verbs, configuration verification and launch syntax. Static source cross-check: 38 distinct Umbriel action verbs and 11 Noctalia IPC verbs present. The older Noctalia integration example's default_size is deliberately not used: Umbriel 1.1.0 uses default_floating_size. Host suite 106 discovered, 102 passed, 4 environment-dependent skips; mock packages/launch/validation failure/version mismatch and six profile combinations passed. No actual Arch VM, installed Umbriel/Noctalia native validators, live graphical session or resource benchmarks run on this host; these are explicit VM acceptance gates.

### GNOME Boxes black-screen launch correction

Umbriel v1.1.0's packaged systemd wrapper ignores `-c` and starts its service with the bare executable. Observed VM process command line was `/usr/bin/umbriel` only, without the trial configuration, and Noctalia was not running. Switch the disposable trial to direct `umbriel -c` launch (not the permanent managed session). Regression mock rejects use of the wrapper; all 106 tests discovered, 102 passed, 4 skipped. Actual VM rendering remains to be tested.

### Optional Noctalia Greeter integration (GNOME Boxes)

VM user confirmed the corrected direct Umbriel session launches. Reported idle
snapshot: 0.0% CPU per Umbriel/Noctalia, 96.7% aggregate idle, 765.4 MiB system
used memory, 184764/312192 KiB resident compositor/shell memory. Not a benchmark.

Added separate opt-in Arch trial package selection and greetd installer. Exact
Greeter v1.7.3 source audited (559bb9691e0ead9fecc19a7e6bc3dcb176ee10bf);
declarative greeter profile uses existing login component and theme wallpaper,
stock authentication stays unchanged, and a distinct session runs the tested
direct launcher as the authenticated user. Backup and TTY recovery documented.
110 host tests discovered, 106 passed, 4 environment skips. Actual graphical
login, PAM/session handoff and logout/re-login not tested in the host.

### Persistent opt-in Noctalia profile and themes

Keep the prior disposable TTY/recovery and greetd session. Opt-in persistent root
contains separated shell config/state/data and Umbriel/Foot configs (no unrelated
TOML autoload). Enable uses existing appearance resolver, native validators,
and isolated profile marker. Super+T offers a keyboard-driven theme selection;
native IPC live reload and wallpaper/palette selection supported with conservative
GUI appearance conflict detection. Queued next-login selection validates before
publishing, backs up mutable GUI settings and only updates theme-owned values,
preserving unrelated state and capsule membership. Noctalia Greeter remains the
independently configured login theme; native greeter sync not enabled yet.
114 tests discovered, 110 passed, four environment skips (with audited
tomlkit 0.15.2 source on host). No live compositor or greeter validation on host;
acceptance on the VM is still required.

### Foot live color updates

User confirmed persistent theme switching works except open terminals. Foot
signals select preloaded light/dark palettes, not a new arbitrary config. Add
OSC color/opacity refresh targeting only same-user Foot processes started with
the persistent profile's exact config path, resolving Linux PTY masters via
fdinfo, checking ownership and rechecking before nonblocking output. No daemon,
no restart and no input injection. New windows use full generated config as
before. Fonts/padding and program-specific truecolor styles are not changed
in existing windows. 117 tests discovered, 113 passed, 4 skipped, including
real PTY byte delivery and exclusion of unrelated terminals. Actual Foot
visual update awaits VM verification.

### Native theme selector

After the user confirmed Foot live refresh in the VM, added the opt-in local
Noctalia v5 panel with existing repository wallpaper previews, component
palette swatches and active/pending status. No new package or daemon. The
installer validates the Umbriel candidate, waits for asynchronous native plugin
enable confirmation, preserves unrelated bindings and rolls back generated
files on failure. Existing profile resolver and native live switching remain
the sole appearance authority. Upstream v5.8.0 Luau parser accepted panel
syntax; 120 repository tests discovered, 116 passed, four environment skips.
The actual Noctalia panel open/layout and switching still need VM acceptance.

### Minimal Impasto-inspired carousel

User requested wallpaper, theme name and accent only, with the original
Impasto-style scrolling. Recover the original Carousel.qml interaction
(centered enlarged tile, navigation then confirm), implement a native
animated three-position loop, Left/Right repeats, click-to-centre and
Enter/center-click apply; Escape cancels. Hide headings, swatch grids, labels
and Apply buttons; display status only while applying or on queue/error.
Browsing does not preview changes to the desktop, and wheel/drag are not
implemented because the pinned native panel API lacks ordinary image/row
wheel or drag callbacks; avoid global input listeners and extra processes.

### Reversible carousel live previews

Put the caption and accent on the lower-left of each wallpaper, remove the
plugin's added opaque background, and reduce panel padding/height. The
Noctalia v5 floating panel's host glass decoration is not configurable per
plugin, so the host tint remains. Native live previews update the wallpaper,
custom palette and existing managed Foot colors after the carousel settles;
no profile marker/WM/Foot config changes until confirmation. Token-scoped
serialized operations restore the exact starting visible scheme/wallpaper on
cancel, recover preview-owned settings on next login after a crash, and
retain unrelated settings. Tested canonical file preservation, stale token
rejection, native IPC rollback, crash recovery, confirmation, and preview
OSC output through a real PTY. Actual graphical acceptance still required.

### Transparent native layer and faster previews

User confirmed the host panel backing remained undesirable and requested less
delay. Replace the floating panel with a transparent Noctalia layer-shell
overlay focused on the current output. An event-driven local service subscribes
to Umbriel's submap stream; the native Super+T action enters the picker submap;
Escape or Super+T leaves it without relying on plugin IPC. Modal arrows and
Enter dispatch to the visible layer; click confirmation resets the submap.
No custom Noctalia binary, external daemon or global input access. Preview now
starts immediately on navigation, coalescing rapid changes behind an in-flight
request; faster carousel easing and no built-in floating-panel animation.
Noctalia global animation speed is unchanged. Native UI visual acceptance
requires the user's VM.

### Native split bar

Recovered the original Impasto snapshot's grouped side arrangement and
resting clock/date, privacy/media activity. Replace the uniform bar backing
with three native capsule groups, suppress whole-bar blur to keep the gaps
clear, and use centered floating control center. Add a validated, reversible
refresh-panel command that leaves the selected profile and Umbriel/Foot
configuration intact. Full notch morph and remaining activities are deferred.
