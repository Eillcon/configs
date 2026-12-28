import QtQuick
import "../core"
import QtQuick.Controls.Basic as C

Rectangle {
    id: root
    required property var capture
    readonly property var appearance: Settings.componentStyle("capture")
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    implicitWidth: row.implicitWidth + 2 * tokens.padding
    implicitHeight: row.implicitHeight + tokens.padding
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: Qt.alpha(colors.background, tokens.backgroundOpacity)
    border.color: colors.border
    border.width: tokens.borderWidth
    MouseArea { anchors.fill: parent }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Math.max(2, Math.round(root.tokens.padding / 2))
        Repeater {
            model: [{id:"region",label:"Region",icon:"󰩭"},{id:"window",label:"Window",icon:"󰣆"},{id:"screen",label:"Screen",icon:"󰍹"}]
            C.Button {
                hoverEnabled: true
                padding: root.tokens.padding
                implicitHeight: Math.round(root.tokens.terminalFontSize * 2 + padding)
                implicitWidth: implicitHeight
                background: Rectangle {
                    radius: Math.min(width / 2, root.tokens.radius)
                    color: parent.checked ? root.colors.accent : parent.hovered ? root.colors.surfaceHover : "transparent"
                }
                contentItem: Text {
                    text: parent.text
                    font.family: root.tokens.fontMono
                    font.pixelSize: Math.round(root.tokens.terminalFontSize * 1.5)
                    color: parent.checked ? root.colors.accentText : root.colors.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                C.ToolTip.visible: hovered
                C.ToolTip.text: modelData.label
                required property var modelData
                text: modelData.icon
                Accessible.name: modelData.label
                checked: root.capture.shape === modelData.id
                onClicked: root.capture.setShape(modelData.id)
            }
        }
        Repeater {
            model: [{id:"file",label:"Save",icon:"󰆓"},{id:"clipboard",label:"Copy",icon:"󰆏"},{id:"editor",label:"Annotate",icon:"󰏫"},{id:"text",label:"OCR",icon:"󱄽"}].filter(x => root.capture.offers(x.id))
            C.Button {
                hoverEnabled: true
                padding: root.tokens.padding
                implicitHeight: Math.round(root.tokens.terminalFontSize * 2 + padding)
                implicitWidth: implicitHeight
                background: Rectangle {
                    radius: Math.min(width / 2, root.tokens.radius)
                    color: parent.checked ? root.colors.accent : parent.hovered ? root.colors.surfaceHover : "transparent"
                }
                contentItem: Text {
                    text: parent.text
                    font.family: root.tokens.fontMono
                    font.pixelSize: Math.round(root.tokens.terminalFontSize * 1.5)
                    color: parent.checked ? root.colors.accentText : root.colors.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                C.ToolTip.visible: hovered
                C.ToolTip.text: modelData.label
                required property var modelData
                text: modelData.icon
                Accessible.name: modelData.label
                checked: root.capture.to === modelData.id
                onClicked: root.capture.to = modelData.id
            }
        }
    }
}
