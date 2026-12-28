import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../core"

Item {
    id: root
    visible: false
    property var history: []
    property var current: null
    property var output: null
    property bool historyOpen: false
    property bool dnd: false
    function toggleHistory(screen) {
        historyOpen = !(historyOpen && output === screen)
        output = screen
        current = null
        expiry.stop()
    }
    function remove(entry) {
        history = history.filter(e => e !== entry)
        if (current === entry) { current = null; expiry.stop() }
        if (entry.live) entry.live.dismiss()
    }
    function activate(entry) {
        if (entry.app === "Screen recorder" && entry.summary === "Recording saved") {
            Quickshell.execDetached(Array.from(Settings.launchArgv.file_manager).concat([Quickshell.env("HOME") + "/Videos/Screenrecordings"]))
            if (current === entry) { current = null; expiry.stop() }
            return
        }
        if (!entry.live) return
        const actions = Array.from(entry.live.actions)
        const action = actions.find(a => a.identifier === "default") ?? actions[0]
        if (!action) return
        action.invoke()
        if (current === entry) { current = null; expiry.stop() }
    }
    function clear() { for (const entry of history.slice()) remove(entry) }
    function receive(n) {
        n.tracked = true
        const entry = {live: n, summary: n.summary, body: n.body, app: n.appName}
        n.closed.connect(() => {
            entry.live = null
            history = history.slice()
        })
        history = [entry, ...history]
        if (history.length > 50) remove(history[history.length - 1])
        if (!dnd && !historyOpen) {
            output = Quickshell.screens[0] ?? null
            current = entry
            expiry.stop()
            if (n.urgency !== NotificationUrgency.Critical) {
                expiry.interval = n.expireTimeout > 0 ? Math.min(n.expireTimeout, 15000) : 5000
                expiry.restart()
            }
        }
    }
    Timer { id: expiry; onTriggered: root.current = null }
    Loader {
        active: Quickshell.env("CONFIGS_SHELL_TEST") !== "1"
        sourceComponent: Component {
            NotificationServer {
                bodySupported: true
                bodyMarkupSupported: false
                actionsSupported: true
                onNotification: n => root.receive(n)
            }
        }
    }
}
