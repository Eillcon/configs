import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "SettingsSafety.js" as Safety

Item {
    id: root
    visible: false
    property bool opened: false
    property bool reopenPending: false
    property var snapshot: null
    property var changes: ({})
    property string error: ""
    property string message: ""
    property string action: ""
    property bool busy: worker.running
    readonly property bool dirty: Object.keys(changes).length > 0
    readonly property bool validDraft: Object.values(changes).every(e => {
        const spec = Settings.settingsMetadata[e.group]?.find(s => s.key === e.key)
        return !!spec && Safety.validValue(spec, e.value)
    })
    property var originalAppearance: null
    signal saved(var appearance)
    readonly property string script: Quickshell.env("HOME") + "/configs/linux/appearance/editor.py"

    function open() {
        opened = true
        if (busy) { reopenPending = true; return }
        reopenPending = false
        changes = ({})
        snapshot = null
        originalAppearance = Settings.appearance
        error = ""
        message = ""
        if (Quickshell.env("CONFIGS_SHELL_TEST") === "1") {
            // Isolated runtime smoke must not read or modify the user's repository.
            snapshot = {theme: Settings.appearance.theme, sha:"test", source:{},
                appearance: Settings.appearance, presets:["minimal"], components:["settings","hover"]}
            return
        }
        request("read")
    }
    function close() {
        opened = false
        reopenPending = false
        if (action !== "save" && originalAppearance !== null)
            Settings.previewAppearance = originalAppearance
        changes = ({})
    }
    function change(group, key, component, value, kind) {
        const id = component + "/" + group + "/" + key
        const next = Object.assign({}, changes)
        next[id] = {group:group, key:key, component:component, value:value, kind:kind || ""}
        changes = next
        error = ""
        message = ""
    }
    function pending(group, key, component) {
        return changes[component + "/" + group + "/" + key]
    }
    function request(which) {
        if (busy || (!snapshot && which !== "read")) return
        if (which !== "read" && !validDraft) { error = "Correct invalid values first"; return }
        error = ""
        message = ""
        action = which
        const args = ["python3", script, which]
        if (which !== "read")
            args.push(JSON.stringify({theme:snapshot.theme, sha:snapshot.sha, changes:Object.values(changes).map(e => {
                const v = e.value !== null && (e.kind === "integer" || e.kind === "decimal" || e.kind === "number") ? Number(e.value) : e.value
                return {group:e.group, key:e.key, component:e.component, value:v}
            })}))
        worker.command = args
        worker.running = true
    }
    function manage(group, operation, id, name) {
        if (busy || dirty || !snapshot?.catalog) return
        action = "manage"
        error = ""
        message = ""
        worker.command = ["python3",script,"manage",JSON.stringify({sha:snapshot.catalog.sha,group:group,operation:operation,id:id,name:name})]
        if (Quickshell.env("CONFIGS_SHELL_TEST") !== "1") worker.running = true
    }
    function cancel() {
        if (busy) return
        changes = ({})
        if (originalAppearance !== null) Settings.previewAppearance = originalAppearance
        snapshot = null
        if (Quickshell.env("CONFIGS_SHELL_TEST") === "1") { open(); return }
        request("read")
    }
    Process {
        id: worker
        stdout: StdioCollector { id: output }
        stderr: StdioCollector { id: errors }
        onExited: (code, status) => {
            const completed = root.action
            root.action = ""
            if (root.reopenPending && completed !== "save") {
                root.reopenPending = false
                Qt.callLater(() => { if (root.opened) root.open() })
                return
            }
            let result
            try {
                // Existing deploy prints some command output before the JSON result.
                result = JSON.parse(output.text.trim().split("\n").pop())
            } catch (e) {
                root.error = errors.text.trim().slice(-600) || "Appearance editor did not return a result"
                return
            }
            if (code !== 0 || result.error) {
                root.error = result.error || "Appearance operation failed"
                if (!root.opened && root.originalAppearance !== null) Settings.previewAppearance = root.originalAppearance
                return
            }
            if (completed === "save" || completed === "manage") {
                root.originalAppearance = result.appearance
                root.changes = ({})
                root.snapshot = result
                Settings.previewAppearance = result.appearance
                root.saved(result.appearance)
                Quickshell.execDetached(["python3", root.script, "refresh"])
            } else if (root.opened) {
                root.snapshot = result
                if (completed === "preview") {
                    Settings.previewAppearance = result.appearance
                    root.message = "Preview only · Apply to save"
                }
            }
        }
    }
}
