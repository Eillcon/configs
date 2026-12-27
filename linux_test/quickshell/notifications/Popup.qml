import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../core"

PanelWindow {
    id: root
    required property var service
    required property bool shown
    readonly property var profile: Settings.componentStyle("notifications")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    anchors.top: true
    margins.top: Settings.panel.height
    implicitWidth: Math.min(screen ? screen.width - 16 : 400, 400)
    implicitHeight: Math.min(screen ? screen.height - Settings.panel.height - 16 : 400, content.implicitHeight + 2 * tokens.padding)
    visible: shown
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "personal-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    Shortcut { sequence: "Escape"; onActivated: { service.historyOpen = false; service.current = null } }
    Rectangle {
        anchors.fill: parent
        color: root.colors.surface
        radius: root.tokens.radius
        clip: true
        ScrollView {
            anchors.fill: parent
            anchors.margins: root.tokens.padding
            contentWidth: availableWidth
            ColumnLayout {
                id: content
                width: root.width - 2 * root.tokens.padding
                spacing: root.tokens.padding
                RowLayout {
                    visible: root.service.historyOpen
                    Layout.fillWidth: true
                    Text { text: "Notifications"; color: root.colors.text; Layout.fillWidth: true }
                    Button { text: root.service.dnd ? "DND on" : "DND off"; onClicked: root.service.dnd = !root.service.dnd }
                    Button { text: "Clear"; onClicked: root.service.clear() }
                    Button { text: "Close"; onClicked: root.service.historyOpen = false }
                }
                Text { visible: root.service.historyOpen && root.service.history.length === 0; text: "Nothing new"; color: root.colors.textMuted }
                Repeater {
                    model: root.service.historyOpen ? root.service.history : root.service.current ? [root.service.current] : []
                    ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: modelData.app; textFormat: Text.PlainText; elide: Text.ElideRight; color: root.colors.textMuted }
                        Text { Layout.fillWidth: true; text: modelData.summary; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: root.colors.text; font.bold: true }
                        Text { Layout.fillWidth: true; text: modelData.body; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: root.colors.text }
                        Repeater {
                            model: modelData.live ? Array.from(modelData.live.actions) : []
                            Button {
                                required property var modelData
                                text: modelData.text || "Open"
                                onClicked: modelData.invoke()
                            }
                        }
                        Button { text: "Dismiss"; onClicked: root.service.remove(modelData) }
                    }
                }
            }
        }
    }
}
