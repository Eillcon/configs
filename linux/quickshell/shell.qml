import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "core"
import "components" as UI

ShellRoot {
    IpcHandler {
        target: "desktop"
        function status(): string {
            return JSON.stringify({theme: Theme.name, profile: Settings.profile,
                layout: Commands.keys("layout"), terminal: Commands.argv("terminal"),
                preview: preview.active})
        }
        function togglePreview(): void { preview.active = !preview.active }
    }
    LazyLoader {
        id: preview
        active: false
        UI.LayerSurface {
            implicitWidth: content.implicitWidth
            implicitHeight: content.implicitHeight
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            UI.Preview {
                id: content
                anchors.fill: parent
                wallpaper: "file://" + Quickshell.env("HOME") + "/" + Settings.appearance.wallpaper
                onDismissed: preview.active = false
                Shortcut { sequence: "Escape"; onActivated: preview.active = false }
            }
        }
    }
}
