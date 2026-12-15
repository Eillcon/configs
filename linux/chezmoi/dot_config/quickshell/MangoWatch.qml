import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: watch
    required property string topic
    required property string snapshotKey
    required property bool available
    property var snapshot: null
    property int retryDelay: 250

    function retry() {
        snapshot = null;
        if (!available || retryTimer.running) return;
        if (retryDelay === 250) console.warn("Mango " + topic + " stream disconnected; retrying");
        retryTimer.interval = retryDelay;
        retryDelay = Math.min(retryDelay * 2, 15000);
        retryTimer.start();
    }

    Timer {
        id: retryTimer
        onTriggered: stream.running = true
    }

    Process {
        id: stream
        // The shell execs mmsg and returns an exit status even when mmsg is absent.
        command: ["/bin/sh", "-c", "exec mmsg watch \"$1\"", "mango-watch", watch.topic]
        Component.onCompleted: if (watch.available) running = true
        onExited: watch.retry()
        stdout: SplitParser {
            onRead: data => {
                try {
                    const payload = JSON.parse(data);
                    if (!Array.isArray(payload?.[watch.snapshotKey])) throw new Error("missing snapshot");
                    watch.snapshot = payload[watch.snapshotKey];
                    watch.retryDelay = 250;
                } catch (error) {
                    console.warn("Mango " + watch.topic + ": " + error);
                }
            }
        }
    }
}
