# Requirements coverage — experimental/full-desktop

Against Desktop_Design_Requirements.md, including the visual design examples. Source implementations are candidates, not proof of live acceptance. The last confirmed complete VM suite and bootstrap were at 1de2640, with a locally customised tag_num=10. Subsequent desktop changes require VM validation. Sixteen source-level JavaScript/configuration checks ran successfully in the connector runtime; this does not establish Python, Qt, Mango or hardware compatibility.

| Section | Candidate source coverage | Remaining / blocked |
|---|---|---|
| Foundation | Arch/Mango/Quickshell/Foot/chezmoi; C theme engine; modular pages; guarded bootstrap | Fresh physical installation and full reproducibility |
| Panel | Reorderable left/center/right modules; workspace names, top/bottom, width, height, opacity, radius, output filter, fullscreen; unified popup placement and sidebar | Narrow surface and opt-in edge auto-hide implemented as candidates; layer-shell exclusive zone remains edge-wide in reserved mode. Floating panel groups (clock left, workspaces center, status and activities right), launcher/title hidden by default, close-free popups and dedicated quick settings, shared-style button colour animations and configurable launcher/title/notification click targets added as candidates. Arbitrary module actions, other animation types and rendered/hover validation remain. |
| Workspaces | Layout selection, overview, presets, save/inspect/preview/restore exact existing app assignments; optional startup preset | Live workspace-index validation replaces hardcoded nine-tag limit. Multi-monitor/multi-tag/duplicate window restoration and automatic capture of complete app launch/layout state remain. |
| Launcher | Apps, actions, file/project/game/unit/symbol/web/command/preset search, clipboard, shortcut reference, ranking, shorthand demo prefixes | General cross-category external search, full contextual result operations and accessibility validation |
| Island & notifications | Clock/media/gaming/audio/notification/recording/privacy/battery pills; expanded media popup; persistent opt-in history, DND | Hover expansion, notification action previews, brightness/USB/update lifecycle and battery hardware checks; remove obsolete timer activity |
| Audio & media | MPRIS metadata/art/controls, seek/repeat/shuffle; mixer, Pulse-compatible routing, shell volume caps | Persistent route profiles and live audio validation; remove lyrics-specific code |
| Themes | Native coordinated engine, palette/style controls, import/export/archive, static wallpapers, app export drafts | Live Zed/Brave/GTK/Qt adapters, login manager, icon/cursor/effects expansion, app compatibility and rendering; remove animation and automatic theme scheduling |
| Capture & privacy | Region/output/window rectangle, gallery, OCR, colour sampling, manual recording, PipeWire capture link attribution | Isolated-window capture, basic annotation and picker, recording quality/source/pause variants, direct device attribution, portal/encoder verification; remove advanced annotation and replay |
| Profiles & automation | Base + stackable modifiers; priority, reversible DND/panel, delay/cooldown, file-based rules and session history | Retained trigger/action types, safe manual testing and input/display/audio rule validation; remove visual rule editor, timer and automatic theme actions |
| Gaming | Steam/exported provider shortcuts/manual games; GameMode/MangoHud/FPS presets | Provider discovery, global running-game optimisation and overlay control, controller status, physical gaming/encoder validation; remove replay, controller test/visualisation and custom per-game editor |
| Phone | Removed from requirements | Source cleanup only; no integration development or acceptance requirement |
| Maintenance | Basic diagnostics, native package workflows, checkpoint/diff, config restore, manual snapshot request, committed config export, personal backup utility | Safe update scheduling/retention, system rollback, real external backup and storage/bootloader configuration; remove graphical package and advanced storage pages |
| Input | Provisional shortcuts, configurable modifier groups, searchable reference, raw editor, chord recording and clipboard draft import/export | Approved keymap live validation, native modal/contextual shortcuts, game whitelist, physical remapping backend |
| Power & devices | Guarded suspend, optional UPower battery and brightnessctl controls | Physical resume, monitor DDC, device/transfer lifecycle |
| Terminal & apps | Existing Foot/Starship/Fastfetch and central theme adapters | Full custom ASCII/animated artwork editor and unsupported app appearance |
| Acceptance | Existing regression suite plus new source tests | Current revision's complete VM regression, live rendering, all feature checks, measurements, physical NVIDIA and 180 Hz testing |

## Single consolidated validation pass

1. Preserve the VM snapshot and review the checkout for local edits. Log out of Mango before pulling linked QML files. Main and the physical host remain untouched.
2. From the VM SSH session:

```sh
cd ~/Projects/configs/linux
git status --short
git pull --ff-only && ./check.sh --all && ./bootstrap.sh
```

If any step fails, do not deploy or migrate. Keep the full error output and fix the batch together.

3. Log into Mango and check the actual running instance (Quickshell logs may otherwise show a dead instance). Run the 30-second sampler once after idle. Test with the provisional direct shortcuts and settings sidebar. Validate each row above as a batch rather than requiring individual approvals. Optional package/hardware absence is blocked, not passed.
4. Do not test shutdown, suspend, privileged updates, recording, destructive cleanup, snapshots, pairing or external backups without explicit choice and appropriate safeguards. Startup preset, suspend, update timer and battery integration default disabled. Replay is excluded and pending source removal; do not enable it. Verify the actual portal and encoder before starting capture.
5. In the final grilling session compare visual appearance at normal/narrow sizes and each theme, responsiveness, keyboard workflow, actual functionality, process/memory/CPU/GPU costs, and source ownership. Then test on physical NVIDIA hardware and a fresh machine before considering migration.

## Technical limits and decisions

Panel group and popup backgrounds now inherit the same generated `effects.background_opacity` as Foot. Candidate implementation separates the three panel groups and menu into bounded layer surfaces, with unblurred wallpaper, reservation/reveal and click-away surfaces. Global layer blur follows the shared theme. Solid-bar mode is removed in favour of separate groups. Rounded-corner clipping, layer ordering, auto-hide, tray popup anchoring and live GPU cost remain to be validated. Per-app overrides are not yet implemented.

No physical input remapper, display manager, new backup daemon or mandatory dependencies were selected without approval. The repository contains optional backend integrations and explicit native workflows rather than simulated functionality. Some of the requested features cannot be considered complete until these decisions and hardware checks are made. The branch is not migration-ready.

## Migration preparation additions

- Opt-in Zed palette generation shares the native transactional theme engine; independent settings remain untouched. Live theme refresh and actual rendering need Zed validation. GTK/Qt/Brave adapters are still outstanding.
- Explicit personal-file archive, checksum verification and restore-drill instructions added. No backup has been performed and no destination has been selected. System-level snapshot rollback remains machine-specific.
- Installation now explicitly selects the experimental branch, and the documented lock shortcut matches the source default. Authentication remains unverified; no PAM changes.
- Added regression cases for optional Zed theme generation and the personal backup helper. Full VM tests and clean/native installation still required. This is not migration approval.

- Popup surface identity now includes its output as well as its placement, and delayed keyboard requests are invalidated by direct menu toggles. Workspace snapshot restoration validates the saved tag on the original monitor, rather than against the union of all outputs. Regression cases added; live multi-monitor and popup-switching tests remain required.

- Automatic gaming now applies the existing configured `Gaming` modifier (DND, panel/activities visibility; automatic theme effects are now excluded and pending cleanup), with rules and manual modifiers retaining precedence. Automatic versus manual state is shown separately. Exact app IDs remain opt-in via `gamingMatch`; native running-game compositor, display and overlay control remain outstanding.

- Added TTY source-level configuration rollback with diff preview, clean-scope protection, explicit confirmation and file/component scope. Structural revision differences are intentionally refused rather than deleting or adding files automatically. Btrfs/system rollback still requires the machine's actual layout and a rehearsed recovery plan.

## Approved scope reduction — 16 December 2026

The 15 exclusions in section 19 of Desktop_Design_Requirements.md supersede earlier coverage and backlog statements. Existing code has not been removed in this documentation revision. Cleanup must remove obsolete runtime processing, UI and shortcut routes, tests and exclusive dependencies while retaining shared functionality; verify the result in the VM. Removed features are not acceptance blockers. The final Super/Alt scheme is now approved; live validation remains required.

## Approved shortcut consolidation — 16 December 2026

The Super/Alt keymap is documented in KEYMAP.md. Arrow focus/move/resize, both workspace move behaviours, direct visual window overview, numbered layout selection with reorder/hide/save, and the requested desktop actions are implemented at source level. No cycling or dedicated gaming-overlay chord. Provisional testing shortcuts are removed; use the launcher. Retained optional Alt+Space VM fallback and recovery/volume/gesture bindings. Live Mango/QML checks remain required, including Super tap, lock, multi-output layout selection and game shortcut inhibition (not implemented). The fifteen approved feature exclusions still require source cleanup.

## Keymap recovery reintroduction

The VM's complete baseline test suite passed at 0ee512e after recovering corrupted Git objects and empty working files. Reintroduced the approved source changes with the C test script rebuilt from that baseline, explicit chord regression tests and an offscreen layout-selector smoke test. The source check confirms unique chords and existing IPC targets. No native compositor patch, feature-removal work, or physical-host change is included. The new VM suite and live session remain unverified.

- VM test of f20b8bd: all existing suites and the 70-binding regression check passed, including Mango parsing. The new layout-selector smoke test failed to import Quickshell's core plugin in the standalone QtTest runner, preventing bootstrap. The selector UI now emits backend requests and receives results; the shell owns the process. Tests exercise the actual UI with a mocked backend, without Quickshell imports. This revision still requires the VM suite and live validation.

## Scope cleanup batch 1

Removed the desktop phone integration, Pomodoro and local/synced lyrics implementation: menu routes, backend actions, timer activity and automation condition, lyrics subprocess and polling, defaults, obsolete tests and optional KDE Connect dependency entry. Existing personal files, installed packages and unrelated update/rule/media timers are untouched. Twelve other exclusions remain; VM validation of this batch is required. Historical coverage above is not a current claim of these three features.

## Scope cleanup batch 2

Removed the visual automation rule builder (JSON editing and panel settings retained), automatic theme effects and shell switching/restore queue logic, animated wallpaper playback and time-based wallpaper rotation. Static theme wallpapers and per-output static overrides remain; legacy wallpaper lists resolve to the first supported still image. Manual theme selection, visual theme editor, palette extraction and scheduled non-theme effects remain. Six of the fifteen exclusions have now had source cleanup; nine remain. No installed packages or personal assets removed. VM tests and live validation pending.

## Scope cleanup batch 3

Removed controller test/input-stream and desktop controller visualisation components, per-game override editor and backend, and instant replay (including gaming lifecycle). Controller status now reads joystick connections and available external battery values on demand; battery attribution and live device support need physical verification. Game discovery, provider/manual launches, opt-in global GameMode/MangoHud launch wrappers and manual screen recording remain. Removed source files may leave obsolete symlinks or copied helpers on existing installations; inspect these separately, do not delete unrelated user data. Ten of fifteen exclusions have source cleanup, five remain. VM suite and live validation pending.

## Scope cleanup batch 4

Reduced screenshot annotation to crop, arrow, text and opaque exported redaction; removed advanced tools and the Swappy route. Colour sampling returns and copies hex only. Removed graphical package management and recursive storage analysis; basic filesystem capacity and native CLI package management remain, including the existing optional update checker. Advanced DSP/equalisation had no implementation in the inspected audio components or dependency list; ordinary mixer and routing are retained. All fifteen exclusions have now been addressed at source level; verify VM regression and live behavior before release. Obsolete installed helpers and packages still require a separate audit; no personal files or live packages removed.

## Application theming adapters

Shared C engine now renders GTK3 and GTK4/libadwaita CSS, Qt6ct 22-role palette and Chromium/Brave theme manifest in the existing rollback transaction. App theme export uses the same templates. GTK imports and Qt/Brave selection are explicit; no application settings/profile overwrite or mandatory new dependency. Yazi/Zed opt-in generation retained. Added validation of generated palette formats and rollback coverage. Actual rendering, selection contrast, live reload behavior, Qt platform theme and login-manager integration remain unverified; see APP_THEMING.md. This is not migration approval.

## Dependency audit preparation

Classified all 33 current declared prerequisites by primary role in DEPENDENCY_AUDIT.md. Added a read-only audit script for live inventory, services, optional backends, retired paths, dangling links and resources; native fallbacks for three optional shell aliases. No prerequisite was removed and no installed package or service changed. Fresh VM output and complete regression suite remain required before deciding removals or performance targets.
