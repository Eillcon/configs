#!/usr/bin/env bash
# Run real Quickshell components with a private runtime and synthetic mmsg.
set -euo pipefail
cd "$(dirname "$0")"
scratch=$(mktemp -d /tmp/qs-core.XXXXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -m 700 "$scratch/runtime" "$scratch/bin"
cp ../../chezmoi/dot_config/quickshell/{MangoState,MangoWatch,BarButton}.qml "$scratch/"
cp core.qml "$scratch/shell.qml"
cat > "$scratch/bin/mmsg" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == watch ]]
attempt="$HOME/$2.started"
case "$2" in
disabled-test)
    touch "$attempt"
    ;;
all-tags)
    if [[ ! -f $attempt ]]; then
        touch "$attempt"
        echo '{"all_tags":[{"monitor":"A","tags":[{"index":8,"is_active":true},{"index":6,"client_count":1},{"index":7},{"index":1}]}]}'
        sleep .4
    else
        echo '{"all_tags":[{"monitor":"B","tags":[{"index":9,"is_active":true}]}]}'
        sleep 5
    fi
    ;;
all-clients)
    if [[ ! -f $attempt ]]; then
        touch "$attempt"
        echo '{"clients":[{"monitor":"A","is_focused":true,"is_visible":true},{"monitor":"A","is_fullscreen":true,"is_visible":false},{"monitor":"A","is_fullscreen":true,"is_visible":true,"is_fakefullscreen":true},{"monitor":"B","is_fullscreen":true,"is_visible":true}]}'
        sleep .4
    else
        echo '{"clients":[{"monitor":"B","is_focused":true,"is_visible":true}]}'
        sleep 5
    fi
    ;;
*) exit 1 ;;
esac
MOCK
chmod +x "$scratch/bin/mmsg"
quickshell_binary=${QUICKSHELL_TEST_BINARY:-/usr/bin/quickshell}
env -i PATH="$scratch/bin:/usr/bin" HOME="$scratch" XDG_RUNTIME_DIR="$scratch/runtime" LANG=C.UTF-8 \
    QT_QPA_PLATFORM=offscreen timeout -k 1 8 "$quickshell_binary" --no-color -p "$scratch/shell.qml" >"$scratch/log" 2>&1 ||
    { cat "$scratch/log"; exit 1; }
if ! grep -F 'PASS: workspace, fullscreen and watcher recovery' "$scratch/log"; then
    cat "$scratch/log"
    exit 1
fi
[[ ! -e $scratch/disabled-test.started ]]
