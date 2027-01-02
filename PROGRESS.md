# Rework progress

Source of truth: AGENTS.md, historical audit and the work committed here. Original reference: Eillcon/old_configs @ ee8b9f35564eeae23382913fedd5ae265db2cc58. Preserve that repository unchanged.

## CachyOS-native migration — 2027-01-01

Foundation: main commit `61eebf6aced2b28380c3b8a6028b2d74d2cfe14c`.
This supersedes the historical Arch OS/boot provisioning stages below; their
records remain historical evidence, not instructions for this branch.

- Removed selected kernels, GPU driver provisioning, repository trust/order
  edits, GRUB/Limine/UKI/Plymouth helpers and boot-theme publication; no packages
  were uninstalled or live system/boot configuration changed during development.
- Existing CachyOS desktop install only; installed dependencies are kept,
  repository versions preferred for missing AUR-capable packages, missing
  packages installed without refreshing the package DB or upgrading the OS.
  Pending local-DB upgrades and an old configs-owned boot hook block package
  installation. OS updates and AUR maintenance are separate user workflows.
- Retained desktop/app selections, Chezmoi transactions, SDDM committed
  publisher, UWSM, greeter adapter, shell, services and settings.
- Host check: `./linux/check.sh` ran 167 tests, 160 passed, 7 skipped;
  skipped real Chezmoi/Hyprland/Foot (2), Quickshell/Wayland (1), Starship
  (3) and installed app integration (1). Bash syntax and git diff check passed.
- Compared each of the 103 generated target file contents against main for
  all three profiles × all three themes: 927/927 SHA-256 hashes identical.
  Actual native package installation, CachyOS compositor/greeter interaction,
  physical hardware, suspend/resume and logout remain unverified.
- First clean CachyOS VM gate and exact commands: [linux/README.md](linux/README.md).
  Package availability and foreign login/session configuration must be checked
  on the actual target. No additional desktop feature scope was introduced.

### CachyOS VM package-name correction — 2027-01-02

First real VM installer preflight reported `python-lark` as unavailable.
The official Extra package providing the same Python module is
`python-lark-parser`. Corrected the manifest and package-set fixture without
changing the calculator or replacing the LaTeX parser, and added a test
reproducing the reported VM repository availability. Host suite: 168
tests, 161 passed, 7 skipped. Real VM installation still needs to resume.

### Qt / Quickshell compatibility repair — 2027-01-02

The user's running CachyOS desktop reported a Quickshell built against Qt
6.12.0 while the system had Qt 6.12.1. Use the actual upstream
`--private-check-compat` probe (verified in the v0.3.2 source) before
installer deployment, and after the normal OS update via `us`.
A compatible binary is untouched. Known mismatch offers configured signed
repository packages first; the candidate executable is tested before install.
The conditional local fallback builds the official Arch stable packaging tag
after review and confirmation, checks the resulting binary before local
installation, and rechecks after installation. No OS pinning, automatic
system upgrade in cpull, root build, or repository changes. Revision
replacement does not kill an existing responding shell if Qt probing fails.
Host suite: 177 tests, 170 passed, 7 skipped. Native pacman transactions,
package builds and actual Qt mismatch recovery still require VM verification.
Direct pacman updates outside `us` do not run the repair. A successful repair
does not force logout or interrupt a running shell solely to reload a binary.

### Routine cpull confirmation fix

Only request package-plan approval when missing native/AUR packages require
a transaction; no generic confirmation for ordinary managed file updates.
Retain conflict replacement, AUR review and Qt repair approvals. Session
setup checks SDDM enablement and the default graphical target before
performing privileged systemctl changes, avoiding unnecessary sudo prompts.
Targeted installer/reconciliation tests: 18 passed, no skips or failures.
VM confirmation remains outstanding.

### Quickshell source archive integrity recovery

VM evidence: both configured repository candidates were correctly rejected
for the Qt 6.12.0/6.12.1 mismatch, build dependencies installed, then the
Arch 0.3.2-1 source archive failed the upstream SHA-256 check. Reproduced
the published archive mismatch on the host. The fallback first attempts
normal makepkg source verification; on failure the known single-source
recipe can use an archive created from an upstream release tag verified
against the pinned maintainer GPG fingerprint. No checksum skipping,
untrusted archive reuse or global keyring modification. Recheck makepkg
source validity before compile, preserve build and package validation.
13 targeted compatibility tests passed; genuine upstream signed v0.3.2
tag fetch, signature verification, archive layout and recipe hash passed.
Native compilation and installation still require VM testing.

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

### Approved theme-specific shell colours and Fastfetch artwork — 2026-12-28

Extend the Stage 8C appearance backend and subsequent settings GUI with:
- Per-theme terminal/shell colours, including ANSI normal and bright colours, foreground/background, cursor and selection, plus Starship prompt colours. Defaults inherit from the resolved theme palette/preset; individual themes can override them so the terminal and prompt visually fit the desktop. Preserve shell behaviour and selected-terminal adapters.
- Per-theme Fastfetch image/logo, independently selectable from the wallpaper. Store user-selected artwork as portable repo assets, with inherited/default logo fallback when no image is provided. Use the selected terminal's supported image rendering or a readable text-logo fallback; do not fetch or generate artwork automatically.
- Both are part of theme creation/editing, preview, reset-to-preset and apply in the future GUI. Deploy through the existing resolver/Chezmoi transaction; changes follow theme selection automatically, without separate manual configuration. Existing terminal windows should update where supported; verify new windows and actual Fastfetch output and document reload limitations.
- Acceptance: test preset inheritance and independent overrides, invalid/missing image handling, selected-app deployment, switching between at least two themes and back, persistence across fresh installation and rollback. Verify coherent shell/prompt colours and distinct Fastfetch artwork on the VM. Keep current defaults until chosen assets and colour overrides are supplied.

Status: planned; no implementation or stage advancement in this entry.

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

### Capture migration checkpoint — 2026-12-28

User requested capture before repairing notification actions (action invocation failed on VM). Restored original attributed Python capture backend and adapted frozen-screen overlay/service; central capture chords, deployment and annotation/OCR packages added. Toolbar uses existing themed buttons rather than exact original segmented glyphs. Photo region/window/screen, save/copy/annotation/OCR paths implemented but not runtime verified. Recording and audio controls, persistent capture settings, exact toolbar parity, cancellation/cleanup and multiscreen validation remain pending. Tests updated but not executed here. Do not mark complete.


## Stage 10 acceptance and Stage 11 roadmap — 2026-12-29

Callum confirmed all 102 tests passed at 728aa50 in the VM. Stage 11 agreed scope: 11A central settings (Super+I); 11B appearance editing (colours, opacity, blur, spacing, typography); 11C display/workspace/compositor; 11D app defaults/shortcuts; 11E persistence, live updates, regression. Keep central source files authoritative and update affected components without unnecessary Quickshell restarts.

### Stage 11A — central settings foundation

Implemented the themed, bounded, lazy settings window using the shared LayerSurface and themed controls; central registry and resolver provide Super+I, application roles and appearance settings. Sidebar contains real resolved appearance, display/workspace, applications and configured shortcuts (including reserved bindings) rather than dummy controls. Appearance can open existing theme selector. Screen follows focused panel at opening, and the selected category survives dismissal during the shell session. Settings participates in panel mutual exclusion, with Escape, toggle, Close and outside dismissal; unsolicited toast does not explicitly close settings. Optional settings component style is validated by the appearance resolver. No editor/persistence added yet: these are next slices, not completed functionality. Existing central deploy mapping includes the new QML; no new packages or services.

Host verification: 104 tests discovered, 100 passed and four genuine installed-program/Wayland tests skipped, including new settings deployment and per-theme component tests and actual Lua binding mock. The live shell test now exercises settings IPC, readiness, toggle and replacement with preview. qmllint wrapper cannot execute missing Qt5 binary; real QML rendering, keyboard/focus, theme switching, and multi-output behavior require VM acceptance. See audit/stage11a-tests.log and linux/quickshell/README.md. Do not declare Stage 11 complete. Next: 11B appearance editors.

### Deferred final refinements (Callum, 2026-12-29)

- Correct notification island spacing, alignment and padding using Recording-20261229-010449-901.mp4; verify theme inheritance.
- Verify runtime Super+N notification history shortcut (registry already reserves it).
- Revisit advanced calculator/graphing only after core desktop work: editable functions, add/remove/visibility, domains, 3D, engineering functions, history/export and live theme styling.

### Stage 11A VM verification — 2026-12-29

Callum supplied Recording-20261229-011234-000.mp4. Terminal visibly reports Ran 104 tests, OK without skips, successful compositor configuration parsing and personal shell restart/configuration loaded. Recording shows settings rendering on F40, scrollable appearance values and navigation through Display & workspaces (vm, 10 workspaces, Virtual-1 1920×1080), Applications (Brave, Zed, Foot, Zsh, Yazi), and scrolling Shortcuts. Stage 11A functional VM checkpoint accepted for observed navigation. Sidebar shrinks when Shortcuts is selected; keep sidebar width fixed across pages and refine readability using theme tokens in 11B. Screenshot evidence does not establish other-theme appearance, outside dismissal, multi-output routing or exact keyboard close interactions. Terminal still shows Hyprland socket bind and Mesa EGL/BlueZ warnings despite successful configuration; do not declare these resolved. Next: Stage 11B editable appearance settings, with existing validated source-profile resolver and deployment integration.

### Stage 11B — active theme appearance editing checkpoint

Callum requested the next stage and specifically disliked the hover changing rounded rectangles into pills. Removed the radius-100 hover override from the bundled Minimal preset and made the shared Button inherit its normal component radius unless the active theme explicitly defines a hover profile. This preserves centrally controlled hover colour and deliberately configurable theme overrides. Settings sidebar width now has identical minimum, preferred and maximum constraints; window expanded to accommodate editors.

Added Appearance Style/Colours/Panel/Preset pages for the active theme (style and colours can target individual components). The UI supports draft edits, inherited values/reset, non-writing Quickshell preview, cancel and explicit Apply. Existing validated appearance resolver validates candidate source (including opaque contrast and fixed palette in wallpaper mode); the editor checks theme ID and source digest, atomically updates only the active theme's JSON under the deployment lock, and restores that source on deployment failure. Existing Chezmoi target transaction is reused; no automatic Git push. Current source path follows existing ~/configs workflow. Apply uses the existing revision-checked live refresh (can restart shell), with a failure report persisted in deployment state. Preview is shell-only and does not change compositor or apps until Apply. Source edit and deployment rollback are covered for normal failures, not power loss or abrupt termination; Stage 11E will handle broader persistence/recovery/live refresh. Creation/duplication/rename/delete of themes/presets, editing preset source, shell colours/Fastfetch editors still outstanding. No new dependencies.

Host: 108 tests discovered; 104 passed, four installed/Wayland checks skipped. New tests cover inherited reset, independent theme preservation, invalid values, stale source, deployment/source rollback and default hover shape. See audit/stage11b-tests.log. Actual QML appearance, input/save/preview and refresh require VM verification. Run full suite and sync; open Super+I, verify hover shape/sidebar, change a theme token, Preview/Cancel, then Apply a small value change and reset after verifying persisted source, theme and compositor. Stage 11B editor checkpoint only, not full roadmap completion.

### Stage 11B VM startup fix

Callum supplied the full VM log: 107/108 tests passed; isolated live shell test and real-home shell refresh failed with AppearanceService.qml line 18 Cannot override FINAL property (`baseline`). All other tests, including real Chezmoi test and source transaction tests, succeeded. The home file transaction had committed before live refresh failed. Renamed the service property and all references to originalAppearance in 442f759. Host retest 108 discovered, 104 passed, four genuine runtime skips. VM must pull, check and apply again; no claimed live runtime success until confirmed.

### Stage 11B VM editor verification — 2026-12-29

Recording-20261229-012534-518.mp4 shows 108 tests, OK, successful config parse and personal shell configuration loaded after the property fix. Settings opens and Style, Colours, Panel and Preset tabs render; hover no longer changes controls into pills and sidebar width remains stable in observed navigation. User changes Blur Enabled to Off and previews (UI reports Preview only · Apply to save; compositor blur intentionally not changed by this preview). At 22–25 s user changes inherited Padding 10 to 50 and previews: editor chrome grows excessively and clips controls, so a preview can obstruct its own cancel/apply controls. Closing/reopening restored normal geometry and navigation to display/applications pages. Record safeguard for Stage 11E/final UI refinement: keep settings recovery controls accessible even during extreme font/padding/geometry preview and after applying a valid large value; constrain editor chrome independently while preserving resolved theme tokens for the desktop and provide reliable cancel/reset. No explicit Apply/persistence or compositor change shown; those remain runtime verification gates. Next Stage 11C display/workspace/compositor controls.

### Deferred power menu functionality — 2026-12-29

Callum reports the power menu functions currently do not actually work. Treat power menu action execution as unverified/nonfunctional, not complete. Before final acceptance test every exposed action (including log out, suspend, restart and shut down) individually on the VM or appropriate hardware, verify the confirmation/cancellation flow and system command result, and fix any missing action wiring or permissions. Do not execute disruptive power actions without explicit user confirmation.

### Expanded Stage 11 settings roadmap approved — 2026-12-29

Callum selected the full specified set of display/monitor, workspace/window management, appearance/personalisation, shell/widget, applications/input, system/hardware and settings-interface features after comparing KDE, GNOME, Noctalia and DMS. The approved scope is captured in ROADMAP.md with implementation dependencies, slice gates, outstanding previously approved features and explicit deferred refinements. Stage 11A/11B VM evidence above is preserved; no new code or tests were run for this planning-only checkpoint. Stage 11C–E identifiers retained and extended by 11F–J. Next: 11C.0 editor safeguards/shared controls (including extreme theme preview recovery and display rollback prerequisite), then 11C.1 workspace/compositor foundation. No feature is accepted solely because it appears in the settings menu. Prior final-refinement items, including nonfunctional power actions, remain open.


### Stage 11C.0 — settings recovery and shared typed controls

Implemented settings-only bounded recovery geometry using the committed theme geometry during preview and compact screen-aware safety limits (padding, font size, radius, border, motion and opacity). The desktop still receives the actual theme values. Sidebar, window size and pinned footer no longer take unbounded preview padding; Close/Escape and Cancel remain recovery paths. The existing appearance editor now uses reusable typed fields, exact numeric input and sliders, toggles, bounded preset chooser, colour swatches, themed contextual tooltips, draft/inheritance/reset indication, inline invalid state and blocked preview/apply for invalid field values. Generated metadata derives numeric limits from the canonical appearance resolver; the resolver remains authoritative for cross-field rules. No new packages or live monitor changes. Explicit hover radius overrides remain available elsewhere; settings recovery controls keep the bounded normal shape.

Added a display trial journal and token-based confirmation/expiry/cancellation transaction with an independent watchdog callback contract, tested against fake display/persistence callbacks. Live Hyprland adapter, independently launched watchdog, actual compositor snapshot/restore and safe confirmation UI remain prerequisites for 11C.2; no display settings are edited yet. Original roadmap features remain unchanged.

Host verification: 115 discovered, 111 passed, four real-environment tests skipped (Chezmoi/Hyprland/Foot, disposable home, Quickshell Wayland and installed applications). Node directly exercised SettingsSafety JS bounds, nonmutation and invalid numerical values; passed. qmllint wrapper unavailable (missing Qt binary). See audit/stage11c0-tests.log. Extended existing live Quickshell smoke to stress extreme padding/font/opacity, compare settings geometry, and cancel/restore; that test requires the VM. Manual VM gate: pull, check and sync, open Super+I, try exaggerated padding/font preview, inspect footer/sidebar, cancel, then verify an applied valid large value remains recoverable and reset it. Verify numerical inputs/sliders, invalid value blocking, hover shapes, tooltip, and palette preview. Do not advance to 11C.1 until VM gate is accepted.


### Stage 11 batch — semantic settings controls and functional settings expansion (2026-12-29)

Callum rejected typing font names, requested research into other shells/OS settings, then requested as much of Stage 11 as possible in one batch. Design references and decisions recorded in linux/settings/README.md: KDE/GNOME, Windows, macOS, Noctalia, and official Quickshell/Hyprland APIs. The original personal shell design and source-of-truth architecture are retained.

**11C.0 / 11E UI:** searchable real Fontconfig-installed interface and monospace font families, inline live type samples, installed icon/cursor theme selections, normal-shape theme controls, switches, a small discrete stepper, exact numeric units (including percent opacity), visual colour well with palette swatches, saturation/value and hue selection plus hex input. Added global search across implemented appearance, desktop, shortcuts, roles and system information; basic/advanced filtering; staged appearance review and validated source-change review for desktop/shortcuts. Existing safety geometry and explicit Apply/Cancel retained. Icon theme generated via supported Quickshell startup pragma; icon theme change needs restart. Cursor XCursor setting follows existing Hyprland environment adapter; system-wide/native-client icon/cursor preview remains limited. Fontconfig explicitly listed in package manifest (already a dependency of the selected stack).

**11C.1 / 11D.3:** validated linux/desktop.json source overrides with declared defaults. Workspace count 1–10 drives persistent compositor rules, numbered bindings, panel and overview. Reduction refused if any removed workspace contains windows or is active on a monitor. Workspace labels, per-workspace layout, default layout cycle head, and dot/number/label indicators. Focus follows mouse/click, edge resize, keyboard resize step, keyboard layout/repeat, pointer sensitivity/acceleration and natural touchpad scrolling. Defaults preserve existing ten-workspace VM behavior/layout/geometry. No monitor assignment or window-rule GUI yet. Connected dimensions are read-only; live display edits remain disabled pending the independent watchdog/trial adapter and hardware verification.

**11D.2 / 11E:** searchable keyboard-chord capture for supported native and shell actions; protected recovery, fixed workspace and reserved/unsupported bindings explicitly read-only; validation checks global conflicts before Apply. Source transaction updates desktop and shortcuts atomically per file under the existing deployment lock and restores originals on ordinary deployment failures. Review shows source properties before/after, not full generated file diff; no automatic Git commit. No alternate compatible application modules currently configured, so Applications reports real role selection and unavailable alternatives rather than fake controls. File associations/autostart/role switching remain outstanding.

**11F:** active theme wallpaper asset selection with image sample; theme catalog now discovered dynamically, carousel respects resolved wallpaper instead of assuming matching filenames. Theme/preset management supports duplicate/create from existing profile, display-name rename and explicit confirmed deletion (active/fallback theme and referenced/fallback presets protected); validates and deploys via transaction. Editing reusable preset source itself, per-monitor wallpapers, palette-mode management, additional font weight/style tokens, independent shell/Fastfetch colours/art and authentication UI remain open. Existing theme/preset assets unchanged. An explicit session wallpaper override can still supersede a theme's own setting. Shell preview is explicit, not a change to compositor/application values until Apply.

**11H / 11J prerequisites:** Super+N now wired through central shortcut registry, shell IPC and existing notification-history service; added isolated live-regression test. Confirmed power menu actions route through a fixed argv helper with updated Hyprland Lua logout dispatch and a failure notification. No power action was executed; user must verify each action individually in suitable environment with consent. System information page reports kernel, actual architecture/CPU, RAM, distribution and home disk usage; broader hardware and maintenance functionality deferred.

Verification here: 120 tests discovered, 116 passed, four real environment checks skipped (same Chezmoi/Hyprland/Foot, disposable live home, Quickshell Wayland, installed applications). New tests cover desktop generated settings, safe reducing count, stale source/conflicts/rollback, installed themes detection, mocked power command and catalog operations. Existing QML live test extended to verify notification-history toggling; not run here. No Qt6/Quickshell live session; no claim of VM/physical acceptance. See audit/stage11-batch-tests.log. VM gate: pull, check, sync, verify font picker/preview, color selection and recovery padding, universal search, workspace count reduction/layout/indicator, input and shortcut review/apply, wallpaper and catalog operations, notification shortcut and system info; do not test disruptive power actions automatically. User asked to batch work ahead of per-slice acceptance; no later stage marked complete on source tests alone. Keep all approved features in ROADMAP.md; next after VM regression is live display trial adapter and remaining functionality, prioritising prior approved features.

### Stage 11 corrections (2026-12-29)

Implemented feedback after the Stage 11 batch: dropdown wheel capture and outer list isolation; graphical HSV/RGB/hex picker; arbitrary valid RGB colours with recovery-only contrast fallback; debounced appearance preview for shell and reversible Hyprland window properties, Foot palette and awww wallpaper; central close confirmation for source drafts with review, keep editing, discard or combined atomic deployment; Audio settings using existing PipeWire dependencies with default devices, volume/mute and active stream mixer. Audio controls are intentionally immediate session controls; routing and EQ remain outstanding. Source drafts do not silently disappear on normal dismissal. Native font/icon/cursor, layer rules and optional Hyprglass changes require apply/restart; recovery geometry stays bounded, and wallpaper palette mode/explicit wallpaper override retain existing semantics. Existing display trial gate is unchanged.

Host test evidence: 122 discovered, 118 passed and four real-environment checks skipped; live Quickshell/Hyprland/PipeWire and physical hardware verification remain pending. See audit/stage11-corrections-tests.log. VM gate: check/sync/verify, verify inner wheel and trackpad at both boundaries, choose extreme colours including identical foreground/background and recover, type/pick HSV/RGB/hex, preview/cancel supported native and shell changes, stage appearance + desktop + shortcut together, exercise all close paths, discard/apply/invalid-conflict handling, and test the Audio page with active playback and input.

### Stage 11 VM catalog regression (2026-12-29)

VM check of the preceding settings batch: 121 of 122 tests passed, including the live Quickshell smoke. The sole failure was the obsolete exact-three-theme catalog assertion, triggered by the valid user-created `test` theme. The check now derives expected theme IDs from source profiles, validates each generated catalog/revision, and separately exercises an additional custom profile with an existing wallpaper in an isolated temporary repository. No user theme is removed or modified; no deployment mapping or package change is needed for this test-only correction. Host rerun: 123 discovered, 119 passed, four environment-dependent checks skipped. VM rerun and deployment/interactive acceptance remain pending.

### Stage 11 confirmation size and theme isolation (2026-12-29)

VM feedback: the unsaved-change confirmation was unnecessarily full-size, and workspace indicator style changed across themes. Confirmation now shrinks its actual layer surface to a compact theme-sized width and content-height list (bounded scrolling for long lists), with scope-labelled change rows and the existing three actions. Workspace indicator style now resolves from per-theme/preset panel overrides and shares the appearance draft/live preview/rollback/transaction instead of writing global desktop settings; accessible from both workspace and panel settings. Legacy global indicator values remain inherited defaults to avoid silently discarding existing user preferences. Functional settings remain global and are labelled accordingly. No new packages or deployment paths; existing generated settings, appearance catalog and panel deployment consume the updated sources.

Host suite: 124 discovered, 120 passed, four real-environment checks skipped. Added an isolated custom theme test covering preview, save, generated theme catalog, unchanged global and other theme source, reset and rejection of legacy global edits. Extended VM smoke to check the compact confirmation dimensions. Actual layer sizing and theme switching on the VM remain to verify.

### Stage 11 settings interaction and shared preset editing (2026-12-29)

Implemented named theme/inherited-preset editing targets (style, colours, panel, wallpaper), shared drafts, revision checks, candidate validation across all affected themes, transactional writes/rollback for both source files and scoped confirmation rows. Theme overrides remain authoritative. Theme manager supports double-click/Select theme; the theme picker launched from settings hides rather than destroys settings, and committed theme selection synchronizes deployment before refreshing. Refresh restores category, component/edit scope, search/advanced and manager navigation/scroll. Theme selection is blocked while drafts are unsaved. Settings no longer dismiss on ordinary click-away; Super+I, focused Escape and global Alt+Q/Super+Q request close and preserve confirmation, with the latter falling back to normal graceful window closing if settings is absent. No new packages or deployed paths. Updated mocked compositor binding and VM smoke contracts. Host suite 125 discovered, 121 passed, four environment-dependent tests skipped. VM visual/interaction gate remains pending.

### Stage 11 VM regression — theme ID and audio node teardown (2026-12-29)

VM output for 7c8d7c0: 124 of 125 tests passed. The live smoke correctly switched to the ISS theme, closed the picker and preserved the Panel category, preset target, component scope and advanced mode. Its readiness assertion incorrectly compared the canonical ID `iss` to the display name `ISS`. Fixed that assertion; also fixed actual AudioSettings null-node dereferences during PipeWire delegate teardown and guarded device references in the panel. The audio page now loads only while selected, and the smoke visits it and tests navigation restoration via IPC after a real shell revision restart. No new dependencies or deployment targets needed. Host suite 125 discovered, 121 passed, four real-environment checks skipped. VM rerun and interactive acceptance remain pending; unrelated font point/pixel-size warnings were not addressed.

### Stage 11 VM asynchronous confirmation resize regression (2026-12-29)

VM rerun of 503905e passed 124 of 125 tests, stopping at the live confirmation resize assertion: the IPC confirmation state was already true while the compositor still reported the prior 780-pixel width. The previous VM run had passed this same dimension check and progressed to theme selection. The smoke now waits for both actual layer-shell dimensions to satisfy the existing compact limits, rather than assuming that geometry is synchronous with the QML state change. The limits and 12-second readiness timeout are unchanged, so a real resize failure still fails the test. No production or deployment changes. VM rerun remains required.

### Stage 11 system-wide appearance preview and seamless theme switching (2026-12-29)

Replaced the sample-only/recovery-frozen experience with real live shell styling, including panel/island shared-token overrides and normal settings geometry. Preview uses differential Hyprland properties and named layer rules, cursor adapter, Foot palette and wallpaper, plus temporary selected app theme files rendered by the canonical Foot/Yazi/Zed adapters. A private recovery journal preserves committed files, avoids external-edit overwrites and restores before Cancel/Apply or startup recovery. Source drafts and per-theme/preset isolation remain separate. Explicit Apply keeps settings open and preserves navigation; close-confirmation Apply still closes.

Generated runtime data and shell code revisions are distinct. Compatible settings/theme deployments commit appearance/catalog and changed functional data via IPC in the existing Quickshell instance, without recreating the bar or active surfaces. Native appearance changes are differential; unrelated functional compositor changes may still need reload, and actual code changes require a scoped restart. Existing Foot typography/opacity, startup-only Quickshell icon theme, and native clients without live reload remain limitations; unmanaged native apps are not claimed to update universally.

Host checks: 127 discovered, 123 passed, four real-environment checks skipped. Tests cover temporary app overlay rollback, external edit protection, differential native commands and mocked hot refresh; the expanded live Wayland test checks actual panel/settings style, compact confirmation, navigation, stable shell instance across theme changes and scoped restart on code changes. Real VM rendering and native behavior remain pending; initial deployment of this code necessarily replaces the old shell once.

### Stage 11 independent profile creation and theme assignment (2026-12-29)

Appearance → Manage now has separate New theme and New preset actions, retaining Duplicate. A fresh preset starts with shared defaults; a fresh theme records its name, selected preset and wallpaper, without copying visual overrides. Added an independent neutral fallback palette so new themes can inherit all colours from presets/defaults without generating theme-specific colour overrides; existing complete palettes are unchanged. For any selected theme, the manager exposes a named preset selector and wallpaper thumbnail picker. Selecting an option explicitly saves that one theme through the catalog/deployment transaction; inactive themes are not activated. Existing session wallpaper overrides are preserved and identified. Success selects the created profile without destroying the manager; validation, stale catalog checks, protected deletion and source/deployment rollback continue to apply.

Host verification: 128 discovered, 124 passed and four actual environment checks skipped. Added creation, inheritance, independent assignment, existing-theme isolation, active deployment, invalid/stale requests and rollback coverage. Existing deploy manifest already includes the updated UI and resolver; no new package or deployment path. Real VM interaction and visual acceptance remain pending.

### Stage 11 integrated appearance browser and direct Apply (2026-12-29)

Appearance opens directly to a horizontal theme/preset browser (themes first, wallpaper thumbnail, colour swatches and font sample) with selected profile settings below. Removed separate Manage and Themes picker buttons from settings; retained creation, duplication, rename, protected delete and explicit Use theme/double-click activation. Single-click selects for editing without activating. Existing and inactive themes and even unused presets can now be edited independently through checked source revisions; only edits affecting the active appearance preview on the actual desktop. The wallpaper field shows a larger uncropped preview and graphical choices. Explicit Apply queues automatically behind an in-flight preview, commits without opening the close-confirmation surface, preserves selected profile/category/scroll and leaves settings open; close with dirty settings still prompts. Existing source/deployment transaction and hot-refresh path retained.

Host suite: 129 discovered, 125 passed, four environment-dependent checks skipped. Added inactive-theme/unused-preset isolation and stale revision coverage; extended the real shell smoke with direct Apply (test-mode commit) before testing close confirmation. VM visual/interaction and runtime verification remain outstanding; existing deployment mappings cover all changed files.

### Stage 11 explicit edit target and live appearance gaps (2026-12-29)

Added a persistent, named Editing Theme/Preset selector below profile cards; the Inheritance tab assigns the selected theme's preset. Selecting a theme follows its inherited preset unless a pending preset draft pins another source. Scope descriptions identify inactive/shared targets, active theme overrides and native limitations. Scoped field choices now list actual consumers (existing legacy overrides remain resettable). Fixed explicit panel padding and borders, island/popup borders, per-component animation duration, and scope-aware animated controls. Added a deployed installed-icon resolver with theme inheritance and size selection to update launcher and notification icons without shell reload. Compatible installed Hyprcursor themes use the native setcursor command; previews require reversible endpoints. Existing Foot fonts/opacity, legacy XCursor, unverified Hyprglass and compositor animation safeguards, and unmanaged native application live appearance remain limitations.

Host suite: 130 discovered, 126 passed and four real-environment tests skipped. Tests cover icon inheritance/size lookup, reversible cursor commands, scoped field metadata, and exact deployment inventory; VM smoke now checks edit target transitions and actual panel padding/border preview. No new package required. VM rendering and native behavior remain to verify.

### Stage 11 island-attached settings refinements (2026-12-29)

Settings now open from the top-centred Dynamic Island on the opening monitor, expanding the visible, input-bounded surface while neighbouring panel capsules make room. The main view uses 92% of screen height and keeps the global Apply, Review and Clear changes footer visible; Apply and Clear changes inherit the active accent when any source draft is dirty. Clear changes restores all staged previews without closing. Profile cards have left/right buttons and keyboard navigation within the selected profile type, preserving single-click editing versus explicit activation; standalone theme picker has arrow buttons too. Removed the settings-only contrast fallback and opacity floor, retaining only recovery geometry constraints. Existing deployment inventory covers every modified file; no new dependency.

Host suite: 130 discovered, 126 passed and four environment-dependent checks skipped. Extended real-shell smoke coverage to assert expansion geometry, profile navigation without activation, identical foreground/background colours and low opacity, accent actions and clear/apply behaviour. Actual Wayland rendering and animation require VM verification.

### Stage 11 shared island geometry, independent profile rails and cursor sizing (2026-12-29)

Extracted the actual launcher/resting-island silhouette into a shared deployed component; settings reserve space for the reverse-rounded top fillets and use it without an outer border. Removed the redundant Close button, preserving shortcut dismissal and unsaved-change confirmation. Widened settings to 108 font units, bounded to the monitor; themes and presets now have independent horizontal lists, wheel/arrow navigation and restored scroll positions. The cursor adapter previously skipped the default legacy Bibata theme: Hyprland 0.56+ cursor-manager source includes XCursor fallback reload, so installed XCursor endpoints now use setcursor as well as Hyprcursor. Added size updates and reversible XCursor theme updates via GTK GSettings, explicit Arch dependencies, both compositor launch environments, startup cursor reload and committed cursor refresh on full deployment. No shell restart is required for a cursor-only edit after this code is deployed. Private client cursor caches may still require reopening.

Host suite: 132 discovered, 128 passed, four environment-dependent checks skipped. Added installed legacy cursor resize/restore, unchanged-adapter and full-refresh command coverage; extended actual shell smoke with shared fillet/outline geometry and independent theme/preset browsing. Real compositor cursor response and visual geometry remain VM acceptance items.

## Lock-style SDDM greeter

Implemented a Qt 6 greeter matching the locker wallpaper, dim layer, clock, date, masked input, and shared island silhouette. Added user/session/keyboard/sign-in and confirmed power controls. Explicit graphical-login provisioning now builds the selected committed appearance via the existing resolver, publishes root-owned versioned assets and atomically selects the theme with a reversible drop-in. The existing installer verifies the theme; no service restart, kernel, PAM or autologin changes. Later desktop theme changes require explicit greeter republish. Eight targeted host tests passed; Python compilation passed. Actual Qt 6 SDDM preview, login and power actions require VM acceptance; see linux/sddm/README.md.

### SDDM boot recording review (2026-12-31)

The 25.6-second VM recording shows TianoCore firmware, the three expected kernel entries plus firmware setup, a black interval, ISS-themed SDDM, another black interval, then Hyprland. The greeter viewport is 16:10 while the desktop is 16:9; the VM profile sets 1920x1080 at scale 1 only in Hyprland. The island uses the same logical dimensions and silhouette as the resting locker. Removed the login keyboard selector at Callum's request; use the system greeter layout, verify it before logging out. The user/session dropdowns, Enter login and confirmed power icons are retained. No bootloader, resolution, PAM or service changes until greeter backend/modes and Plymouth runtime logs are confirmed. The graphical Plymouth splash was not visible in sampled frames; suspend/resume remains unverified. Targeted SDDM host tests passed; real greeter visual and keyboard acceptance pending.

### Monitor-dependent SDDM display (2026-12-31)

VM journal confirms SDDM uses X11 with the stock DisplayCommand, Hyprland's Virtual-1 is 1920x1080@60 at scale 1, and localectl reports GB/UK keyboard configuration. SDDM now has a separate root-owned, reversible VM-only Xsetup adapter derived from the existing saved single-output monitor profile (no fixed resolution in the greeter). It chains the stock hook, checks virtualization and the actual advertised X11 modes, selects the saved mode when supported and falls back to preferred resolution; multiple outputs and physical profiles are left to the display server. Conflicting custom hooks/backends and unsupported saved scale/layouts are refused. VM package mapping includes xorg-xrandr; the installer passes the profile to provisioning and verifies the adapter. Rollback removes only the managed display drop-in. The 16 targeted SDDM tests and 13 installer plan tests passed locally; all profiles resolved. Actual Xorg mode change and greeter login require VM testing. Plymouth services complete about one second apart; visual splash and handoff are still unverified, with no bootloader or kernel changes made.

### Shared blurred lock and greeter password pill (2026-12-31)

Both password fields now use the same deployed PasswordBackdrop.qml. A bounded padded wallpaper-only texture and rounded Qt Quick MultiEffect mask blur the background without capturing input or other UI. Tint and opacity follow the island; blur enable matches the compositor/panel/island theme settings and blur strength uses the compositor's size and pass tokens. The Qt kernel is an approximation of Hyprland blur. Only the background fades; empty input remains focusable with no visible cursor, and effect resources are unloaded when hidden/disabled. Password geometry, PAM/SDDM authentication, shortcuts and recovery remain unchanged. The component is copied by the root-owned SDDM publisher and Chezmoi mapping; QtQuick.Effects is supplied by the existing Qt 6 declarative dependency. Added tests for shared deployment, theme overrides and wallpaper-only sampling; refreshed stale exact inventory entries for previously deployed locker/idle files. 18 targeted SDDM tests passed, Python compilation passed, manifest inventory matches 101 targets. The host lacks a usable Qt 6 runtime/linter, so actual shader rendering and visual blur matching require the VM.

### Immediate password pill and warm session locker (2026-12-31)

Removed the opacity reveal delay from the shared password backdrop; its tint appears in the same update as the first character and the bounded effect is instantiated before input when blur is enabled. The separate locker now preloads at personal session startup, caches the wallpaper asynchronously and accepts lock-only IPC requests; it is not part of the desktop shell's reload lifecycle. The session helper reuses compatible idle code and retires outdated lockers only if neither requested, secure nor authenticating. Theme appearance data reloads independently from committed active.json, code watching is disabled, and only PAM success releases a requested lock. The helper confirms compositor secure state using a monotonic request serial, retains the original cold path and hyprlock recovery, and does not change the logind/hypridle trigger. This trades an additional idle Quickshell instance and wallpaper cache for lower lock startup latency. 18 targeted SDDM tests and 11 mocked locker tests passed; bash syntax checks passed. Actual repeated lock/unlock, preload/theme changes, compositor timing and sleep integration require VM verification.

### Remove idle locker overhead after VM lag report (2026-12-31)

Callum reported system-wide lag after the warm-lock checkpoint, with six reported compositor acquisition times of 200–307 ms. The recording and lock timings do not establish a CPU/GPU bottleneck. Restore the one-shot standalone locker, remove the resident process and wallpaper preload, and keep asynchronous wallpaper decoding during an actual lock. The session helper no longer starts a locker; during shell revision replacement it may request retirement of a legacy idle locker through its guarded IPC (never kill a secure or pending lock). Preserve the immediate password tint and allocate the bounded blur shader only while the password box is visible. Keep PAM-only release, lock guard, hyprlock recovery, and existing logind trigger; no global compositor settings or monitor changes. SDDM uses the same lazy component through its existing publisher. Targeted host checks: 10 mocked lock tests and 18 SDDM tests passed; broader shell/deployment tests could not import the targets module in the partial workspace. VM acceptance: idle shell instance count, responsiveness with recording stopped, repeated Super+L/unlock and password appearance (including the possible return of cold-start latency). If lag persists, capture process CPU, memory and compositor/render diagnostics before further changes.

### Restore login checkpoint after VM graphics recovery (2026-12-31)

The diagnostic rollback to fab1824 did not eliminate the slow rendering or sweep artefacts, and an older independent VM exhibited the same regression. The guest kernel reported -virgl despite the host having the Virtio GL packages and the VM XML requesting accel3d=yes; the live QEMU device was virtio-vga. On the CachyOS host, after shutting down the VM, explicitly replacing device='virtio-vga' with device='virtio-vga-gl' in the saved libvirt video model, defining the resulting XML and starting the VM through virsh produced +virgl in the Arch guest. Hyprland reported 0–4.9% CPU in two idle top samples, versus an earlier process-lifetime observation of 279%; these measurements are not directly comparable. Callum reported that the desktop is much quicker. Restore the f9d250c code tree (lazy password blur, one-shot lock process and SDDM display adapter); only this progress note differs. Keep the VM graphics configuration host-side, not imposed on physical systems by the desktop installer. Recheck the greeter, lock and visual responsiveness after redeployment; the absence of all swipe artefacts has not yet been explicitly confirmed.

### Smoother desktop startup handoff (2026-12-31)

VM logs show the greeter connects at 6.50 s after kernel start, password authentication takes 0.22 s, SDDM starts the selected session at 10.12 s, and the UWSM Wayland environment is ready at 12.83 s (about 3.34 s after password submission). A direct Hyprland session exhibited the same perceived delay. Callum identified the visible flat-colour compositor frame before wallpaper/dock and disliked the dock entrance animation. Set the compositor fallback background from the resolved Hyprland background token (including live preview/rollback), disable compositor splash rendering, and suppress the personal-panel layer entrance animation. Initialise dock geometry from its monitor's logical width instead of the transient unconfigured window width; suppress initial size animations while retaining normal theme-controlled interaction motion. Skip the legacy idle-locker retirement IPC on a fresh shell start; live revision replacement retains guarded migration. Wallpaper still starts independently at the earliest existing compositor-start hook with no awww transition; no duplicate wallpaper process, persistent locker, authentication, bootloader, or UWSM change. This reduces avoidable startup work and mismatched visuals but cannot make the wallpaper visible before the compositor exists. Host checks: 3 startup tests (including fresh and replacement mocked shell paths), mocked Lua configuration execution, shell syntax, 10 lock tests and 18 SDDM tests passed. Actual first-frame geometry, login timing and runtime visuals require VM verification.

### Responsive transient overlays (2026-12-31)

Follow-up VM recording shows the theme picker appearing over the desktop; the shortcut press itself is not visible, so no key-to-frame latency is claimed. The picker decoded full wallpaper images synchronously on construction; use asynchronous card-sized thumbnails instead. Remove the settings reveal animation and normal application launcher expansion/fade on opening, retain other island motion and launcher input/selection behavior, and prevent the additional compositor layer entrance animation on personal-surface and impasto-capture. Launcher icons decode asynchronously at icon size. The screenshot still captures the original frame via grim and waits for its frozen image; no change to screenshot correctness or capture process dependencies. Log request-handler activation times, screenshot grab and image-ready times on demand, not continuous polling, to separate IPC/client delay from shell/capture work. Settings and theme picker remain on-demand LazyLoaders; no extra resident process or startup preloading. All changed sources already belong to existing deployment mappings. Four targeted startup tests passed (static policy plus mocked launch); Qt runtime/linter is unavailable on the host, so actual visual responsiveness, keyboard control and capture timings require VM verification.

### Desktop visual startup and settings latency follow-up (2026-12-31)

- Inspected VM recordings: TianoCore/early boot, a black interval before SDDM, and a separate compositor/wallpaper/panel handoff after login. No bootloader, PAM, SDDM or kernel settings changed without a measured cause; recovery entries remain intact.
- Removed desktop island geometry and opacity animations, including asynchronous media discovery; the shared lock island retains its existing motion. Added one-shot journal milestones for wallpaper submission and shell IPC readiness.
- Fixed redundant full wallpaper decoding in fixed-palette settings reads. Read-only profile resolution checks wallpaper catalog paths, sizes and headers; preview, edits, and deployment retain full image validation. Cold snapshot comparison in the test workspace: 343 ms versus 2.5 ms, with identical response. Appearance and desktop settings now log data-ready times separately from activation.
- Verification: `test_settings_read.py` (1) and `test_startup.py` (4) pass; live VM rendering and boot timing still to be checked.
- VM: `git pull --ff-only && ./linux/sync.sh --home --apply`, reboot, open settings twice, then inspect `qs log -p ~/.config/quickshell/personal/shell.qml | grep -E 'Overlay settings|Settings .* data ready'` and `journalctl -b -t configs-startup -o short-monotonic --no-pager`.

### 2026-12-31 — custom Starship Powerline checkpoint

- Replaced the historical prompt with the two-line split requested by Callum:
  time, identity, directory and contextual languages on the left; repository
  (outer right), branch/detached hash, Git state counts and active operation on
  the right. File segment excluded. Dynamic visible-segment transitions and
  mirrored 15-point accent-to-foreground palette, with automatic black/white
  text contrast. Narrow windows put Git on a separate row to retain data.
- Added theme/preset and Starship-scoped gradient settings (foreground,
  background, light, dark; 0–33% increment), using existing transactional
  Chezmoi renderer and reversible app-preview file overlay. Existing terminal
  sessions pick up changes at the next prompt redraw, not retroactively.
- The installer already resolves Python, Git, Starship and JetBrains Mono
  Nerd Font for VM/laptop/desktop; no extra package or installer change.
- Verification: real Starship 1.28.1, six new prompt tests passed (including Git
  changes, stash, ahead/behind/divergence, detached HEAD, conflict/merge,
  Python detection, gradients/contrast and conditional transitions); real
  generated output checked for F40/ISS/Pantheon. Full check: 171 test methods,
  four environment-dependent skips and six historical package-inventory
  subtest failures, reproduced on untouched c523cbe. No new failures.
  Actual Foot glyph rendering, graphical Appearance interactions, real
  Chezmoi/Hyprland and other environment-dependent integration remain VM gates.
- VM: `git pull --ff-only && ./linux/sync.sh --home --apply`, then `exec zsh`.
  Run `python3 -m unittest discover -s linux/tests -p test_starship.py -v`.
  In Foot, test home vs repo, language detection, dirty/clean state; Super+I →
  Appearance → Style → Scope → Starship; change gradient and press Enter in
  an existing terminal, then Discard and repeat to confirm rollback.

### 2026-12-31 — Starship live gradient correction

VM report: prompt colours remained fixed during theme switching, and rounded
outer edges were missing. The earlier prompt used RGB cells, which the existing
Foot ANSI live palette writer could not recolour; the theme carousel only sent
the ordinary Foot palette. Foot now reserves 240–248 (four gradient
background/contrast pairs, error colour), uses the same resolved palette for
startup and live OSC updates, and Starship renders those indexed cells when
Foot is selected. The carousel, settings preview/rollback, commit and sync
refresh paths send the prompt palette as well as the existing ANSI palette.
Rounded outer caps added; internal transitions remain angled and prompt
width accounts for the caps. No dependency changes. The foreground default
remains 15 percentage points per visible segment; light accents close to the
theme foreground naturally produce subtler differences.

Verification: eight Starship tests passed with real Starship 1.28.1, including
exact F40/ISS/Pantheon slot colours, contrast, startup/live payload parity,
gradient-only updates and reversal, cap placement, terminal width and native
Git status. Full suite: 173 tests, same six historical package-inventory
subtest failures and four environment skips as before. Actual Foot display
recolouring and graphical carousel still need VM verification.

VM: `git pull --ff-only && ./linux/sync.sh --home --apply`. Press Enter once
to replace the old RGB prompt with indexed cells, then switch themes with
Super+T without entering another command. Test Cancel and Confirm; the same
visible prompt should recolour, as should a gradient adjustment in Starship
Appearance settings. Targeted test:
`PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s linux/tests -p test_starship.py -v`.

### Theme inheritance reset (2026-12-31)
- Appearance now offers a theme-wide Reset to preset defaults and individual source-override resets. The global action removes style, colours, panel, wallpaper and component overrides (including variants), preserves the theme identity/preset assignment, and leaves independent preset drafts alone. A reset of a newly drafted override removes that draft rather than creating a meaningless deletion.
- Uses the existing debounced preview and transactional Apply/Clear changes, including rollback; no dependencies or deploy target changes are required. Themes with no explicit/preset wallpaper use their matching asset or the F40 fallback; explicit session wallpaper overrides retain priority.
- F40 source now contains only its name and Minimal preset assignment. This also removes its old fixed colour palette, so it uses the inherited baseline palette; ISS, Pantheon and the shared Minimal preset files are unchanged.
- Validation: reset draft-generation JS assertions, transactional preview/save/rollback and wallpaper fallback tests. The historical package fixture/count failures also reproduce on the previous main revision. Actual Quickshell/Wayland preview and keyboard/mouse acceptance remain a VM gate.
- VM: `git pull --ff-only && ./linux/sync.sh --home --apply`; select an overridden theme, reset one setting, Clear changes, then reset the theme and Apply (use a disposable theme to avoid losing wanted overrides). Verify a preset edit is not staged by reset.

### Automatic SDDM appearance synchronisation (2026-12-31)

- The real-home deployment transaction now synchronises SDDM after the source
  edit and Chezmoi state commit have succeeded, before live refresh. The
  appearance editor's save/select/manage paths, Super+T, command-line wallpaper
  overrides, cpull and csync all converge here. Dry-run, verify, preview, preview
  restoration, failed transactions and disposable homes do not publish system
  assets. Committed active.json and wallpaper bytes are checked against their
  deployment hashes; mutable source/preview data is not substituted.
- Provisioning installs an isolated root-owned publisher, fixed greeter
  templates and approved wallpaper catalog. An account-specific sudoers rule
  allows only the fixed executable with no arguments and NOSETENV; requests
  contain validated greeter-only values and an approved image digest. No
  passwordless repository code execution, arbitrary QML or wallpaper uploads,
  or service control is permitted. Admin authentication is needed for initial
  provisioning and changed trusted helper/template/catalog assets. No new
  packages are required.
- The publisher serialises and stages complete immutable root-owned themes,
  then atomically selects the managed drop-in. No service restart, PAM, boot or
  display-backend change. Unchanged selections are no-ops; conflicting local
  configuration fails closed. Failures leave the home commit and previous
  greeter intact where publication has not completed, and report a retryable
  warning and sddm-sync-error.txt. Retained version cache is bounded.
- Focused host verification: 24 SDDM tests passed, 14 installer tests passed,
  and 22 deployment tests ran with one real-Chezmoi integration skip. Full
  suite retains the seven prior baseline failure entries (six historical
  package fixture/count subtests and one F40 Starship gradient expectation).
  Root sudoers installation, real Chezmoi, Qt6/SDDM authentication and actual
  next-greeter behaviour remain VM acceptance gates; host has no sudo/SDDM
  runtime. Upstream SDDM Seat.cpp reloads configuration when creating a new
  display, so the next normal greeter is the intended publication boundary.
- VM: run `cpull` in an interactive terminal, authorise the initial publisher
  installation, then `python3 ~/configs/linux/tools/sddm_theme.py --verify`.
  Preview/cancel a different theme and confirm the managed drop-in and greeter
  directory are unchanged; commit a different theme/wallpaper and verify again.
  Confirm the SDDM MainPID is unchanged, then log out normally and verify the
  expected wallpaper/appearance. See linux/sddm/README.md for repair and rollback.

## Stage 11S extension — Limine bootloader (2026-12-31)

- User approved Limine alongside the existing systemd-boot recovery path. Native Arch Limine, efibootmgr, btrfs-progs and binutils are explicit manifest dependencies; no AUR boot scripts are required. Checked current Arch package file list and upstream Limine v12 configuration syntax.
- Reuse persistent selected CachyOS and LTS UKIs and Plymouth, provision a distinct EFI executable/config beside (not over) the existing loader, and create a firmware entry without changing BootOrder. One-shot testing and explicit activation/rollback are separate operations. VM-only gate retains the earlier UKI layout safety restrictions.
- Root-owned manager refreshes the binary/menu after package transactions. Restricted, fixed theme publication is wired to successful real-home committed deployment through csync/cpull/GUI, with approved converted JPEG assets; never previews.
- Explicit paired Btrfs recovery root and UKI snapshots, bounded to two entries; root subvolume ID embedded and recovery fstab adjusted. No automatic snapshots, destructive restore, or Snapper/AUR dependency. Snapshot and actual boot paths have not been exercised in a VM by the agent.
- Host suite: 193 tests, 186 passed, seven skipped (native applications/environment absent), zero failures. Baseline 46bd012 had six stale package assertion subtests and one stale F40 Starship colour assertion; reconciled test expectations with already committed dependencies/colours plus new Limine dependencies. No unrelated theme or prompt behaviour modified. Shell syntax and git diff checks pass. See linux/README.md for VM acceptance and rollback commands.

## Stage 11S — unified Arch installer (2027-01-01)

- User's laptop VM report showed all selected packages installed, FAT /boot, Btrfs root, but **legacy BIOS**, no EFI variables or EFI/Linux UKIs. The former unconditional VM Limine invocation was incorrect. Detect firmware independently of filesystem and preserve existing loader. Recognised generated GRUB menus are checked/staged with stock and selected kernel/initramfs entries, syntax and external entry checks, backed up and atomically replaced only when needed. Never write MBR/firmware boot code; defer unknown layouts or a same-transaction GRUB package-version change. Limine/Plymouth EFI UKI migration remains deferred for BIOS; compatible existing UEFI recovery layouts can use the same guarded path on physical hardware.
- One normal-user entry point `linux/install.sh` detects chassis/VM/GPU/filesystems, prompts for package/repository/recovery approvals, bootstraps Python if needed, fully upgrades native packages and reviews selected missing/newer AUR packages, uses the canonical resolver, deploys/validates Chezmoi, reconciles trusted SDDM, selected login shell and Mise, system/user services, boot compatibility, and prints per-stage OK/DEFERRED/FAILED. Existing network managers and non-managed home files remain protected. `--pull` fast-forwards before apply and cpull uses this exact path; csync remains config-only. Physical deployment uses real-account/profile guards rather than the old VM-only rejection.
- Kept the old individual tools for diagnostics/recovery but they are no longer mandatory installation steps. No automatic reboot, firmware conversion, loader default switch or SDDM restart. Unknown GPU/boot/repository conflicts fail or defer explicitly rather than guessing. Physical hardware/runtime, actual clean Arch package and GRUB/EFI boot acceptance remain pending. Slow SDDM login requires VM timing evidence; no speculative performance changes.
- Host tests: 205 executed, 198 passed, 7 native/environment-dependent skips, no failures. Twelve new tests cover firmware/profile selection, secure boot, legacy GRUB candidate validation, idempotence, unified default path, AUR version comparison, alias wiring and conflicting network manager preservation. Existing expectations updated for dynamic GPU selection, physical profile guard and idempotent SDDM call. Shell syntax and diff checks passed.

## Stage 11S — copy-last transcript across installer reload (2027-01-01)

- Successful cpull/csync use same-PID exec of Zsh; the old precmd hook previously never emitted the end marker, leaving the installer output uncopiable. Explicitly finish the block before wrapper reloads, and retain the active index across direct exec to finish it on the new shell's first prompt.
- Exclude plain cl requests from command transcripts so repeated copies remain on the last actual command, not cl's own status or transcript output. Preserve prior completed blocks and clear semantics. Previously incomplete records are not retroactively inferred.
- Real PTY regression with Zsh and util-linux script (optional pexpect test harness) passes cpull and csync reload with fake installer outputs, repeated cl --print, and direct exec. Full host suite: 206 tests, 199 passed, 7 environment-dependent skips, no failures. Zsh syntax and diff checks passed. VM target: sync, exec Zsh, run csync then cl twice; actual VM clipboard backend remains to be checked.

## CachyOS-native — default dark application appearance (2027-01-02)

- Set the GTK/GSettings and Qt6ct dark defaults independently of the personal theme engine, with the managed helper deployed by Chezmoi and called at graphical startup and successful live home sync. Merge only relevant INI keys, leaving icon/font/cursor and unrelated preferences in place; existing explicit native app theme choices may still override system preference. No package, privilege, OS or boot changes.
- Host suite: 186 tests, 179 passed, 7 environment-dependent skips; no failures. New tests cover defaults, preservation of unrelated settings, idempotence and symlink refusal. Actual GTK/Qt rendering and portal propagation on the CachyOS VM still require user verification: run cpull, check `gsettings get org.gnome.desktop.interface color-scheme`, reopen native applications.

## CachyOS-native — Zed launcher command (2027-01-02)

- VM reported `zed: command not found`. The Arch/CachyOS package remains named `zed`, while its installed editor CLI is `/usr/bin/zeditor` (Arch package file list verified). Corrected the central app module so generated shell environment, Hyprland and Quickshell editor consumers resolve the packaged executable. No package, theme or OS changes.
- Host suite: 186 tests, 179 passed, 7 environment-dependent skips, 0 failures. Updated resolver, compositor and Zsh regression expectations. Actual VM launch still unverified; after cpull run `zeditor --foreground`.
