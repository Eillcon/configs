import QtQuick
import QtQuick.Controls
import "../components" as UI
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../core"

Item {
    id: root
    required property var service
    required property bool shown
    readonly property var profile: Settings.componentStyle("island")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    implicitHeight: Math.min(360, content.implicitHeight + 2 * tokens.padding)
    visible: opacity > 0
    opacity: shown ? 1 : 0
    enabled: shown
    Behavior on opacity { NumberAnimation { duration: Motion.duration; easing.type: Motion.curve } }
    Shortcut { sequence: "Escape"; onActivated: { service.historyOpen = false; service.current = null } }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: Math.min(implicitWidth / 2, Settings.panel.height / 2)
        topLeftRadius: 0
        topRightRadius: 0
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
                    Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; text: "Notifications"; color: root.colors.text; Layout.fillWidth: true }
                    UI.Button { appearance: root.profile; text: root.service.dnd ? "DND on" : "DND off"; onClicked: root.service.dnd = !root.service.dnd }
                    UI.Button { appearance: root.profile; text: "Clear"; onClicked: root.service.clear() }
                    UI.Button { appearance: root.profile; text: "Close"; onClicked: root.service.historyOpen = false }
                }
                Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; visible: root.service.historyOpen && root.service.history.length === 0; text: "Nothing new"; color: root.colors.textMuted }
                Repeater {
                    model: root.service.historyOpen ? root.service.history : root.service.current ? [root.service.current] : []
                    ColumnLayout {
                        id: notificationEntry
                        required property var modelData
                        Layout.fillWidth: true
                        TapHandler { acceptedButtons: Qt.RightButton; onTapped: root.service.remove(modelData) }
                        RowLayout {
                            Layout.fillWidth: true
                            TapHandler { onTapped: root.service.activate(modelData) }
                            spacing: root.tokens.padding
                            Rectangle {
                                Layout.preferredWidth: root.tokens.terminalFontSize * 3
                                Layout.preferredHeight: root.tokens.terminalFontSize * 3
                                radius: width / 2
                                color: root.colors.surface
                                Image {
                                    id: notificationImage
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    source: modelData.live && modelData.live.image && !String(modelData.live.image).startsWith("image://icon/") ? modelData.live.image : ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }
                                Image {
                                    id: appImage
                                    anchors.centerIn: parent
                                    width: parent.width * 0.65
                                    height: width
                                    source: modelData.live && modelData.live.appIcon ? Quickshell.iconPath(modelData.live.appIcon, "") : ""
                                    asynchronous: true
                                    visible: !notificationImage.visible && source.toString() !== "" && status === Image.Ready
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !notificationImage.visible && !appImage.visible
                                    text: "󰂚"
                                    font.family: root.tokens.fontMono
                                    font.pixelSize: Math.round(root.tokens.terminalFontSize * 1.4)
                                    color: root.colors.accent
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Math.max(1, Math.round(root.tokens.padding / 4))
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.summary
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.family: root.tokens.fontFamily
                                        font.pixelSize: Settings.panel.clockFontPixels
                                        font.weight: Font.DemiBold
                                        color: root.colors.text
                                    }
                                    Text {
                                        Layout.maximumWidth: 100
                                        text: modelData.app
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.family: root.tokens.fontFamily
                                        font.pixelSize: Settings.panel.dateFontPixels
                                        color: root.colors.textMuted
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.body
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    font.family: root.tokens.fontFamily
                                    font.pixelSize: Settings.panel.dateFontPixels
                                    color: root.colors.textMuted
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            visible: actionRepeater.count > 0
                            spacing: root.tokens.padding
                            Repeater {
                                id: actionRepeater
                                model: modelData.live && !(modelData.app === "Screen recorder" && modelData.summary === "Recording saved") ? Array.from(modelData.live.actions).filter(a => a.identifier !== "default") : []
                                UI.Button { appearance: root.profile;
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    text: modelData.text || "Open"
                                    checked: index === 0
                                    onClicked: { if (notificationEntry.modelData.app === "Screen recorder") root.service.activate(notificationEntry.modelData); else modelData.invoke() }
                                }
                            }
                        }
                        UI.Button { appearance: root.profile; visible: root.service.historyOpen; text: "Dismiss"; onClicked: root.service.remove(modelData) }
                    }
                }
            }
        }
    }
}
