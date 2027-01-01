pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var launchArgv: ({})
    FileView {
        path: Quickshell.shellPath("roles.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.launchArgv = JSON.parse(text()) }
            catch (error) { console.warn("Application roles:", error) }
        }
    }
    function argv(role: string): var {
        return root.launchArgv[role] || []
    }
    function terminal(command: var): var {
        return root.argv("terminal").concat(command)
    }
}
