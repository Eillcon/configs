import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: prefs
    property var data: ({})
    readonly property var panel: data.panel ?? ({})
    readonly property var clipboard: data.clipboard ?? ({})
    readonly property var profiles: data.profiles ?? [{name: "General", dnd: false}]
    readonly property var rules: data.rules ?? []
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/quickshell/desktop.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) prefs.data = parsed;
            } catch (error) { console.warn("Desktop preferences: " + error); }
        }
    }
}
