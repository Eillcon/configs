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
    property bool displayHistory: false
    property var displayEntries: []
    function refreshDisplay() {
        if (!shown) return
        displayHistory = service.historyOpen
        displayEntries = service.historyOpen ? service.history : service.current ? [service.current] : []
    }
    onShownChanged: refreshDisplay()
    Component.onCompleted: refreshDisplay()
    Connections {
        target: root.service
        function onHistoryChanged() { root.refreshDisplay() }
        function onHistoryOpenChanged() { root.refreshDisplay() }
        function onCurrentChanged() { root.refreshDisplay() }
    }
    implicitHeight: Math.min(360, content.implicitHeight + 2 * tokens.padding)
    visible: opacity > 0
    opacity: shown ? 1 : 0
    enabled: shown
    Behavior on opacity { NumberAnimation { duration: root.tokens.animationMs; easing.type: Motion.curve } }
    Shortcut { sequence: "Escape"; onActivated: { service.historyOpen = false; service.current = null } }
    component HistoryControl: Rectangle {
        id: control
        required property string glyph
        required property string description
        property bool selected: false
        signal triggered()
        Layout.preferredWidth: Math.round(root.tokens.terminalFontSize * 2.2)
        Layout.preferredHeight: Layout.preferredWidth
        radius: Math.min(width / 2, Settings.componentStyle("hover").style.radius)
        color: selected ? root.colors.accent : mouse.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
        Text {
            anchors.centerIn: parent
            text: control.glyph
            font.family: root.tokens.fontMono
            font.pixelSize: root.tokens.terminalFontSize * 1.3
            color: control.selected ? root.colors.accentText : root.colors.text
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: control.triggered()
        }
        UI.ThemeTooltip {
            visible: mouse.containsMouse
            text: control.description
        }
    }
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
                    visible: root.displayHistory
                    Layout.fillWidth: true
                    spacing: Math.max(4, root.tokens.padding / 2)
                    Text { font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.clockFontPixels; font.weight: Font.DemiBold; text: "Notifications"; color: root.colors.text; Layout.fillWidth: true }
                    HistoryControl { glyph: root.service.dnd ? "󰂛" : "󰂚"; description: root.service.dnd ? "Disable do not disturb" : "Enable do not disturb"; selected: root.service.dnd; onTriggered: root.service.dnd = !root.service.dnd }
                    HistoryControl { glyph: "󰆴"; description: "Clear notifications"; onTriggered: root.service.clear() }
                    HistoryControl { glyph: "󰅖"; description: "Close notifications"; onTriggered: root.service.historyOpen = false }
                }
                ColumnLayout {
                    visible: root.displayHistory && root.displayEntries.length === 0
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: root.tokens.padding
                    Layout.bottomMargin: root.tokens.padding
                    spacing: 4
                    Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.family: root.tokens.fontMono; font.pixelSize: root.tokens.terminalFontSize * 2; text: "󰂚"; color: root.colors.textMuted }
                    Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.family: root.tokens.fontFamily; font.pixelSize: Settings.panel.dateFontPixels; text: "No notifications"; color: root.colors.textMuted }
                }
                Repeater {
                    model: root.displayEntries
                    ColumnLayout {
                        id: notificationEntry
                        required property var modelData
                        Layout.fillWidth: true
                        TapHandler { acceptedButtons: Qt.RightButton; onTapped: root.service.remove(modelData) }
                        RowLayout {
                            Layout.fillWidth: true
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
                                    source: modelData.live && modelData.live.appIcon ? Icons.path(modelData.live.appIcon,root.tokens.iconTheme) : ""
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
                                TapHandler { onTapped: root.service.activate(notificationEntry.modelData) }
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
                            HistoryControl { Layout.alignment: Qt.AlignVCenter; glyph: "󰅖"; description: "Dismiss notification"; onTriggered: root.service.remove(notificationEntry.modelData) }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            visible: actionRepeater.count > 0
                            spacing: root.tokens.padding
                            Repeater {
                                id: actionRepeater
                                model: modelData.live && !root.service.isCapture(modelData) ? Array.from(modelData.live.actions).filter(a => a.identifier !== "default") : []
                                UI.Button { appearance: root.profile;
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    text: modelData.text || "Open"
                                    checked: index === 0
                                    onClicked: { if (root.service.isCapture(notificationEntry.modelData)) root.service.activate(notificationEntry.modelData); else modelData.invoke() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
