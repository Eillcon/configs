import QtQuick
import QtQuick.Controls
import "../components" as UI
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../core"

PanelWindow {
    id: root
    required property var service
    required property bool shown
    readonly property var profile: Settings.componentStyle("island")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    anchors { top: true; left: true; right: true }
    readonly property real expandedWidth: Math.min(screen ? screen.width * 0.42 : 400, 400)
    margins.left: screen ? Math.max(0, Math.floor((screen.width - expandedWidth) / 2)) : 0
    margins.right: margins.left
    implicitWidth: expandedWidth
    implicitHeight: Math.min(screen ? screen.height - Settings.panel.height - 16 : 400, content.implicitHeight + 2 * tokens.padding + Settings.panel.height)
    visible: shown
    exclusiveZone: -1
    color: "transparent"
    WlrLayershell.namespace: "personal-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    Shortcut { sequence: "Escape"; onActivated: { service.historyOpen = false; service.current = null } }
    Rectangle {
        anchors.fill: parent
        color: root.colors.background
        radius: Math.min(implicitWidth / 2, Settings.panel.height / 2)
        topLeftRadius: 0
        topRightRadius: 0
        clip: true
        ScrollView {
            anchors.fill: parent
            anchors.margins: root.tokens.padding
            anchors.topMargin: Settings.panel.height + root.tokens.padding
            contentWidth: availableWidth
            ColumnLayout {
                id: content
                width: root.width - 2 * root.tokens.padding
                spacing: root.tokens.padding
                RowLayout {
                    visible: root.service.historyOpen
                    Layout.fillWidth: true
                    Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; text: "Notifications"; color: root.colors.text; Layout.fillWidth: true }
                    UI.Button { text: root.service.dnd ? "DND on" : "DND off"; onClicked: root.service.dnd = !root.service.dnd }
                    UI.Button { text: "Clear"; onClicked: root.service.clear() }
                    UI.Button { text: "Close"; onClicked: root.service.historyOpen = false }
                }
                Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; visible: root.service.historyOpen && root.service.history.length === 0; text: "Nothing new"; color: root.colors.textMuted }
                Repeater {
                    model: root.service.historyOpen ? root.service.history : root.service.current ? [root.service.current] : []
                    ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        TapHandler { acceptedButtons: Qt.RightButton; onTapped: root.service.remove(modelData) }
                        Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; Layout.fillWidth: true; text: modelData.app; textFormat: Text.PlainText; elide: Text.ElideRight; color: root.colors.textMuted }
                        Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; Layout.fillWidth: true; text: modelData.summary; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: root.colors.text; font.bold: true }
                        Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; Layout.fillWidth: true; text: modelData.body; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: root.colors.text }
                        Repeater {
                            model: modelData.live ? Array.from(modelData.live.actions) : []
                            UI.Button {
                                required property var modelData
                                text: modelData.text || "Open"
                                onClicked: modelData.invoke()
                            }
                        }
                        UI.Button { visible: root.service.historyOpen; text: "Dismiss"; onClicked: root.service.remove(modelData) }
                    }
                }
            }
        }
    }
}
