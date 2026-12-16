# Requirements coverage — experimental/full-desktop

Against Desktop_Design_Requirements.md, including the visual design examples. Source implementations are candidates, not proof of live acceptance. The last confirmed complete VM suite and bootstrap were at 1de2640, with a locally customised tag_num=10. Subsequent desktop changes require VM validation. Sixteen source-level JavaScript/configuration checks ran successfully in the connector runtime; this does not establish Python, Qt, Mango or hardware compatibility.

| Section | Candidate source coverage | Remaining / blocked |
|---|---|---|
| Foundation | Arch/Mango/Quickshell/Foot/chezmoi; C theme engine; modular pages; guarded bootstrap | Fresh physical installation and full reproducibility |
| Panel | Reorderable left/center/right modules; workspace names, top/bottom, width, height, opacity, radius, output filter, fullscreen; unified popup placement and sidebar | Narrow surface and opt-in edge auto-hide implemented as candidates; layer-shell exclusive zone remains edge-wide in reserved mode. Floating panel groups (clock left, workspaces center, status and activities right), launcher/title hidden by default, close-free popups and dedicated quick settings, shared-style button colour animations and configurable launcher/title/notification click targets added as candidates. Arbitrary module actions, other animation types and rendered/hover validation remain. |
| Workspaces | Layout selection, overview, presets, save/inspect/preview/restore exact existing app assignments; optional startup preset | Live workspace-index validation replaces hardcoded nine-tag limit. Multi-monitor/multi-tag/duplicate window restoration and automatic capture of complete app launch/layout state remain. |
| Launcher | Apps, actions, file/project/game/unit/symbol/web/command/preset search, clipboard, shortcut reference, ranking, shorthand demo prefixes | General cross-category external search, full contextual result operations and accessibility validation |
| Island & notifications | Clock/media/timer/gaming/audio/notification/recording/privacy/battery pills; expanded media popup; persistent opt-in history, DND | Hover expansion, notification action previews inside island, direct brightness/USB/transfer/update lifecycle, battery hardware and timing checks |
| Audio & media | MPRIS metadata/art/controls, seek/repeat/shuffle/local lyrics; mixer, Pulse-compatible routing, shell volume caps | DSP/AutoEQ/compressor/limiter/noise gate/suppression, balance and persistent route profiles; select and test DSP/lyrics backends |
| Themes | Native coordinated engine, visual palette and style controls, import/export/archive, wallpaper collections/rotation/per-output/animation, profile/time rules, app export drafts | Supported live Zed/Brave/GTK/Qt adapters, login manager, icon/cursor/effects expansion, sunrise/sunset; app compatibility and rendering |
| Capture & privacy | Region/output/window rectangle, gallery, native annotation with crop/redaction/undo, OCR language/editable result, colour formats, recording/replay, PipeWire capture link attribution | Isolated-window capture, complete colour history/magnifier, accurate blur preview, recording quality/source/pause variants, direct device attribution; renderer/portal/encoder verification |
| Profiles & automation | Base + stackable modifiers; priority, reversible DND/panel/theme, delay/cooldown, app/time/workspace/network/Bluetooth/timer conditions and session history | All requested trigger/action types, manual test UI, privileged or disruptive operations; solar/device/idle/power/display/audio/input rule validation |
| Gaming | Steam/exported provider shortcuts/manual games; per-game args/environment, GameMode/MangoHud/FPS presets; opt-in owned replay lifecycle; controller background and test UI | Full provider databases, running-game optimization and overlay control, vibration/deadzones/compatibility, physical gaming/encoder validation |
| Phone | Reachable paired device selection, multiple file/text share, optional private share-request metadata | Incoming/progress/history completion, remote controls, iOS limitations and actual pairing |
| Maintenance | Package queries/orphans/cache preview, guarded native operations, opt-in scheduled read-only checks, storage estimates, checkpoint/diff, native restore, manual snapshot request, committed config export | Full update scheduling/retention, cleanup/duplicate recovery, system rollback and external personal-data backup; explicit storage and bootloader configuration |
| Input | Provisional shortcuts, configurable modifier groups, searchable reference, raw editor, chord recording and clipboard draft import/export | Final keyboard scheme, native modal/contextual shortcuts, game whitelist, physical remapping backend |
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
4. Do not test shutdown, suspend, privileged updates, recording, destructive cleanup, snapshots, pairing or external backups without explicit choice and appropriate safeguards. Automatic replay, startup preset, suspend, update timer and battery integration default disabled. Verify the actual portal and encoder before starting capture.
5. In the final grilling session compare visual appearance at normal/narrow sizes and each theme, responsiveness, keyboard workflow, actual functionality, process/memory/CPU/GPU costs, and source ownership. Then test on physical NVIDIA hardware and a fresh machine before considering migration.

## Technical limits and decisions

Panel group and popup backgrounds now inherit the same generated `effects.background_opacity` as Foot. Candidate implementation separates the three panel groups and menu into bounded layer surfaces, with unblurred wallpaper, reservation/reveal and click-away surfaces. Global layer blur follows the shared theme. Solid-bar mode is removed in favour of separate groups. Rounded-corner clipping, layer ordering, auto-hide, tray popup anchoring and live GPU cost remain to be validated. Per-app overrides are not yet implemented.

No DSP stack, physical input remapper, display manager, new backup daemon or mandatory dependencies were selected without approval. The repository contains optional backend integrations and explicit native workflows rather than simulated functionality. Some of the requested features cannot be considered complete until these decisions and hardware checks are made. The branch is not migration-ready.

## Migration preparation additions

- Opt-in Zed palette generation shares the native transactional theme engine; independent settings remain untouched. Live theme refresh and actual rendering need Zed validation. GTK/Qt/Brave adapters are still outstanding.
- Explicit personal-file archive, checksum verification and restore-drill instructions added. No backup has been performed and no destination has been selected. System-level snapshot rollback remains machine-specific.
- Installation now explicitly selects the experimental branch, and the documented lock shortcut matches the source default. Authentication remains unverified; no PAM changes.
- Added regression cases for optional Zed theme generation and the personal backup helper. Full VM tests and clean/native installation still required. This is not migration approval.

- Popup surface identity now includes its output as well as its placement, and delayed keyboard requests are invalidated by direct menu toggles. Workspace snapshot restoration validates the saved tag on the original monitor, rather than against the union of all outputs. Regression cases added; live multi-monitor and popup-switching tests remain required.

- Automatic gaming now applies the existing configured `Gaming` modifier (DND, panel/activities visibility and theme), with rules and manual modifiers retaining precedence. Automatic versus manual state is shown separately. Exact app IDs remain opt-in via `gamingMatch`; native running-game compositor, display and overlay control remain outstanding.

- Added TTY source-level configuration rollback with diff preview, clean-scope protection, explicit confirmation and file/component scope. Structural revision differences are intentionally refused rather than deleting or adding files automatically. Btrfs/system rollback still requires the machine's actual layout and a rehearsed recovery plan.
