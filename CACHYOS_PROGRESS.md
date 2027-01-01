# CachyOS / Impasto checkpoint log

Active plan: [CACHYOS_ROADMAP.md](CACHYOS_ROADMAP.md). Individual feature approval is required before stripping. No other removal is authorised by this entry.

## Removal 1/15 — screen-time tracking (2027-01-01)

- User decision: approve; no additional comments.
- Removed dedicated recorder/backend, panel, bar and widget faces, and four exclusive graphics components; removed startup, IPC, module and panel catalogue, keybind, bundled profiles and QML registrations.
- Existing usage-history files are untouched. Legacy desktop-widget and shortcut keys are ignored on read and no longer emitted to the generated keys file. Kept shared application metadata, statistics, calendar, timer and all other services; package manifests unchanged (no exclusive dependency identified).
- Validation: six static regression checks passed; all imported Python and JSON parsed; qmldir targets exist; `bash -n linux/impasto/setup` and `git diff --check` passed.
- Runtime limitation: real Qt/Quickshell and Lua compiler unavailable in the executor; no VM run or RAM improvement measured. Chezmoi/installer migration remains C3, not implemented here. No installer run.
- VM source check: `python -m unittest discover -s linux/tests -p test_impasto_stripping.py -v`. Upstream source check may be run with `bash linux/impasto/setup check` once its check-only prerequisites are present; not an installation. Runtime checks once the shell is deployed: no screen-time menu or binding, its IPC name is rejected, no `screentime.py` process, and stats/calendar/timer/other retained features work. Existing history stays in place.
