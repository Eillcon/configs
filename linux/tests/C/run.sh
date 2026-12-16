#!/usr/bin/env bash
# Offline checks only. No compositor, GUI or live IPC.
set -euo pipefail
cd "$(dirname "$0")"
unset MANGO_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS
help=$(mmsg --help 2>&1)
for query in 'watch all-tags' 'watch all-monitors' 'watch all-clients' 'watch focusing-client' 'get layouts' 'dispatch <func>'; do
    grep -Fq "$query" <<< "$help"
done
config=../../chezmoi/dot_config/mango/config.conf
# The workspace limit is user-configurable; check a positive integer instead of a fixed default.
awk -F= '
    /^[[:space:]]*tag_num[[:space:]]*=/ {
        count++
        value=$2
        sub(/[[:space:]]*#.*/, "", value)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
        if (value !~ /^[1-9][0-9]*$/) invalid=1
    }
    END { exit !(count == 1 && !invalid) }
' "$config" || { echo "Expected one positive tag_num setting" >&2; exit 1; }
grep -q '^bind=.*toggleworkspaceoverview,all$' "$config"
grep -q '^bind=.*spawn,quickshell ipc call desktop layouts
grep -q '^bind=.*restore_minimized$' "$config"

# Parse only. Recognition does not prove overview scope or rendered results.
mango -p -c <(printf 'var=test_leader,SUPER+CTRL\nbind=${test_leader},u,toggleoverview\n')
for action in toggleoverview toggleworkspaceoverview,all setlayout,monocle restore_minimized tagsilent,2,0 togglefloating togglefullscreen togglemaximizescreen minimized; do
    mango -p -c <(printf 'bind=SUPER,u,%s\n' "$action")
done
if mango -p -c <(echo 'bind=SUPER,u,invalid_test_command') >/dev/null 2>&1; then
    echo 'Mango parser did not reject an unknown dispatch' >&2
    exit 1
fi

# Model the desired consumer contract with synthetic snapshots, including EOF.
# Client fields are test assumptions pending a usable multi-output session.
# Each full snapshot replaces old state. A disconnected stream cannot imply idle.
jq -e '
  [foreach .[] as $event ({};
    if $event.lost then {}
    elif $event.all_tags then
      .tags = ($event.all_tags | map({key:.monitor, value:[.tags[] | select(.is_active or .client_count>0) | .index]}) | from_entries)
    elif $event.clients then
      .fullscreen = [$event.clients[] | select(.is_visible and .is_fullscreen) | .monitor]
      | .focused = [$event.clients[] | select(.is_focused) | .monitor]
    else error("unexpected event") end)]
  | .[1].tags == {"HEADLESS-1":[1,5],"HEADLESS-2":[5]}
    and .[1].focused == ["HEADLESS-1"] and .[1].fullscreen == ["HEADLESS-2"]
    and .[2] == {} and (.[3] | has("fullscreen") | not)
    and .[4] == {"tags":{"HEADLESS-2":[1]},"fullscreen":[],"focused":[]}
' events.json >/dev/null
sample=$(./sample.sh 1 "$$")
[[ $(grep -c "^pid=$$ .*pss_KiB=[1-9]" <<< "$sample") == 2 ]]
grep -q '^system_busy_pct=' <<< "$sample"
echo 'Mango help, configured actions, synthetic snapshot replay and sampler passed'
python -B test_display.py
python -B test_desktop_tool.py
python -B test_cl_copy.py
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_profiles.qml
./core.sh
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_launcher.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_island.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_panel_layout.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_style_draft.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_calendar.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_tray.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_panel_status.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_notifications.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_notification_list.qml
 "$config"
if grep -Eq '^bind=.*,(switch_layout|overcircle)(,|$)' "$config"; then echo 'Unexpected cycling binding' >&2; exit 1; fi
grep -q '^bind=.*restore_minimized$' "$config"

# Parse only. Recognition does not prove overview scope or rendered results.
mango -p -c <(printf 'var=test_leader,SUPER+CTRL\nbind=${test_leader},u,toggleoverview\n')
for action in toggleoverview toggleworkspaceoverview,all setlayout,monocle restore_minimized; do
    mango -p -c <(printf 'bind=SUPER,u,%s\n' "$action")
done
if mango -p -c <(echo 'bind=SUPER,u,invalid_test_command') >/dev/null 2>&1; then
    echo 'Mango parser did not reject an unknown dispatch' >&2
    exit 1
fi

# Model the desired consumer contract with synthetic snapshots, including EOF.
# Client fields are test assumptions pending a usable multi-output session.
# Each full snapshot replaces old state. A disconnected stream cannot imply idle.
jq -e '
  [foreach .[] as $event ({};
    if $event.lost then {}
    elif $event.all_tags then
      .tags = ($event.all_tags | map({key:.monitor, value:[.tags[] | select(.is_active or .client_count>0) | .index]}) | from_entries)
    elif $event.clients then
      .fullscreen = [$event.clients[] | select(.is_visible and .is_fullscreen) | .monitor]
      | .focused = [$event.clients[] | select(.is_focused) | .monitor]
    else error("unexpected event") end)]
  | .[1].tags == {"HEADLESS-1":[1,5],"HEADLESS-2":[5]}
    and .[1].focused == ["HEADLESS-1"] and .[1].fullscreen == ["HEADLESS-2"]
    and .[2] == {} and (.[3] | has("fullscreen") | not)
    and .[4] == {"tags":{"HEADLESS-2":[1]},"fullscreen":[],"focused":[]}
' events.json >/dev/null
sample=$(./sample.sh 1 "$$")
[[ $(grep -c "^pid=$$ .*pss_KiB=[1-9]" <<< "$sample") == 2 ]]
grep -q '^system_busy_pct=' <<< "$sample"
echo 'Mango help, configured actions, synthetic snapshot replay and sampler passed'
python -B test_display.py
python -B test_desktop_tool.py
python -B test_cl_copy.py
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_profiles.qml
./core.sh
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_launcher.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_island.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_panel_layout.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_style_draft.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_calendar.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_tray.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_panel_status.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_notifications.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tst_notification_list.qml
