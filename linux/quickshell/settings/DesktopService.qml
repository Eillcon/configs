import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "SettingsSafety.js" as Safety

Item {
    id: root
    visible: false
    property var snapshot: null
    property var fields: ({})
    property var bindings: ({})
    property string defaultLayout: ""
    property string action: ""
    property double readStarted: 0
    property string error: ""
    property var diffRows: null
    readonly property bool busy: worker.running
    readonly property bool dirty: Object.keys(fields).length > 0 || Object.keys(bindings).length > 0 || defaultLayout !== ""
    readonly property bool validDraft: Object.keys(fields).every(key => {
        const spec = Settings.desktopMetadata.find(f => f.key === key)
        return !!spec && Safety.validValue(spec, fields[key])
    })
    property bool opened: false
    function clear() {
        fields = ({}); bindings = ({}); defaultLayout = ""; diffRows = null; error = ""
    }
    function open() {
        opened = true
        if (busy) return
        clear()
        snapshot = null
        if (Quickshell.env("CONFIGS_SHELL_TEST") === "1") {
            snapshot = {source:{}, values:Settings.desktop, layouts:Settings.shortcuts.layouts,bindings:[],roles:Settings.roles,roleOptions:{},systemInfo:{}}
        } else request("read")
    }
    function close() { opened = false; if (!busy) clear() }
    function fieldEdit(key,value) {
        fields = Object.assign({}, fields, {[key]:value})
        diffRows = null; error = ""
    }
    function bindingEdit(key,value) {
        bindings = Object.assign({}, bindings, {[key]:value})
        diffRows = null; error = ""
    }
    function setLayout(value) { defaultLayout = value; diffRows = null; error = "" }
    function draftRequest() {
        const values = {}
        for (const key in fields) {
            const spec = Settings.desktopMetadata.find(f => f.key === key)
            values[key] = fields[key] !== null && ["integer","decimal"].includes(spec.kind) ? Number(fields[key]) : fields[key]
        }
        const changes = {desktop:values,bindings:bindings}
        if (defaultLayout) changes.defaultLayout = defaultLayout
        return {sha:snapshot.sha, changes:changes}
    }
    function request(which) {
        if (busy || (which !== "read" && (!snapshot || !validDraft))) return
        if (Quickshell.env("CONFIGS_SHELL_TEST") === "1") return
        error = ""
        action = which
        if (which === "read") readStarted = Date.now()
        const args = ["python3", Quickshell.env("HOME") + "/configs/linux/settings/editor.py", which]
        if (which !== "read") args.push(JSON.stringify(draftRequest()))
        worker.command = args; worker.running = true
    }
    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onExited: code => {
            let result
            try { result = JSON.parse(output.text.trim().split("\n").pop()) }
            catch(e) { root.error = "Settings operation did not return a result"; return }
            if (code !== 0 || result.error) { root.error = result.error || "Settings operation failed"; return }
            if (root.action === "diff") root.diffRows = result.diff
            else {
                root.snapshot = result
                root.clear()
                if (root.action === "read") console.info("Settings desktop data ready: " + (Date.now()-root.readStarted) + " ms")
                if (root.action === "save")
                    Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/configs/linux/appearance/editor.py", "refresh"])
            }
        }
    }
}
