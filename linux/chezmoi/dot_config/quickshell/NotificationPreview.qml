import QtQuick

QtObject {
    id: preview
    property bool allowed: true
    property bool quiet: false
    property int duration: 5000
    property var current: null

    onAllowedChanged: if (!allowed) clear()
    onQuietChanged: if (quiet) clear()

    function offer(entry) {
        if (!allowed || quiet || !entry) return;
        current = entry;
        timeout.restart();
    }

    function clear() {
        timeout.stop();
        current = null;
    }

    property Timer timeout: Timer {
        interval: preview.duration
        onTriggered: preview.clear()
    }
}
