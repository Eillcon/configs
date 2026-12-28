import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "core"
import "components" as UI
import "panel" as Bar
import "notifications" as Notices
import "capture" as Capture

ShellRoot {
    // Deploy the complete configuration transaction first, then restart on
    // a changed revision. Avoid watching individual files mid-transaction.
    Component.onCompleted: Quickshell.watchFiles = false
    SystemClock { id: wallClock; precision: SystemClock.Minutes }
    Capture.Service { id: captureService }
    Variants {
        model: Quickshell.screens
        Capture.CaptureOverlay {
            required property var modelData
            screen: modelData
            capture: captureService
        }
    }
    IpcHandler {
        target: "capture"
        function open(): void { captureService.open("", "photo", "", 1) }
    }
    Notices.Service { id: notificationService }
    Variants {
        id: panels
        model: Quickshell.screens
        Bar.Panel {
            required property var modelData
            screen: modelData
            clock: wallClock.date
            notices: notificationService
            testMode: Quickshell.env("CONFIGS_SHELL_TEST") === "1"
        }
    }
    IpcHandler {
        target: "desktop"
        function status(): string {
            return JSON.stringify({theme: Theme.name, profile: Settings.profile,
                layout: Commands.keys("layout"), terminal: Commands.argv("terminal"),
                revision: Settings.revision, panelCount: panels.instances.length,
                panels: panels.instances.map(p => ({screen: p.screen ? p.screen.name : "", height: p.barHeight, visible: p.visible, workspace: p.activeWorkspace, geometry: p.geometryStatus, connectivity: p.connectivityIds, networkKind: p.networkKind})),
                preview: preview.active,
                previewReady: preview.active && preview.item !== null})
        }
        function togglePreview(): void { preview.active = !preview.active }
        function closePreview(): void { preview.active = false }
    }
    LazyLoader {
        id: preview
        active: false
        UI.LayerSurface {
            id: window
            // The preview is a bounded surface on one screen, not an overlay over all outputs.
            screen: Quickshell.screens.length ? Quickshell.screens[0] : null
            implicitWidth: Math.min(content.implicitWidth, Math.max(1, (screen ? screen.width : 440) - 32))
            implicitHeight: Math.min(content.implicitHeight, Math.max(1, (screen ? screen.height : 720) - 32))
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
