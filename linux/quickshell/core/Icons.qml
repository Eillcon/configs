pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root
    readonly property string close: "×"
    readonly property string back: "‹"
    readonly property string forward: "›"
    readonly property string check: "✓"
    readonly property string play: "▶"
    readonly property string wanted: JSON.stringify([...new Set([Settings.componentStyle("panel").style.iconTheme,Settings.componentStyle("island").style.iconTheme])])
    property string requested: ""
    property var themes: ({})
    function load() {
        if (!loader || loader.running || requested===wanted) return
        requested=wanted
        loader.command=["python3",Quickshell.shellPath("scripts/icon-theme.py"),...JSON.parse(wanted)]
        loader.running=true
    }
    onWantedChanged: load()
    Component.onCompleted: load()
    property Process loader: Process {
        stdout: StdioCollector { id: output }
        onExited: code=> {
            if (code===0 && root.requested===root.wanted) {
                try { root.themes=JSON.parse(output.text) } catch(e) { console.warn("Cannot read installed icon theme") }
            }
            Qt.callLater(root.load)
        }
    }
    function path(name,theme) {
        if (!name) return ""
        return themes[theme]?.[name] ?? Quickshell.iconPath(name,true)
    }
}
