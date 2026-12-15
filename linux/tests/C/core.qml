import QtQuick
import Quickshell

ShellRoot {
    MangoState { id: mango }
    MangoState { id: unavailable; available: false }
    MangoWatch { available: false; topic: "disabled-test"; snapshotKey: "unused" }
    BarButton {
        id: pill
        theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
                  foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2 })
        pill: true
        label: "1"
        selected: true
    }
    Timer {
        property int stage: 0
        interval: 20
        repeat: true
        running: true

        onTriggered: {
            const initialTags = mango.visibleTags("A").map(tag => tag.index).join(",");
            const secondTags = mango.visibleTags("B").map(tag => tag.index).join(",");
            if (stage === 0 && !unavailable.clientsReady && unavailable.visibleTags("A").length === 0
                    && initialTags === "1,2,3,4,6,8"
                    && mango.focusedClient?.monitor === "A"
                    && !mango.fullscreenOutputs.has("A")
                    && mango.fullscreenOutputs.has("B")
                    && pill.color.toString() === "#dddddd") {
                stage++;
            } else if (stage === 1 && !mango.tagsByOutput.A && mango.focusedClient === null
                       && !mango.fullscreenOutputs.has("B")) {
                stage++;
            } else if (stage === 2 && !mango.tagsByOutput.A
                       && initialTags === "1,2,3,4" && secondTags === "1,2,3,4,9"
                       && mango.focusedClient?.monitor === "B" && mango.fullscreenOutputs.size === 0) {
                console.info("PASS: workspace, fullscreen and watcher recovery");
                Qt.quit();
            }
        }
    }
}
