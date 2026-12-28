import QtQuick
import "../core"
import "../components" as UI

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
            model: [{id:"region",label:"Region"},{id:"window",label:"Window"},{id:"screen",label:"Screen"}]
            UI.Button {
                appearance: root.appearance
                required property var modelData
                text: modelData.label
                checked: root.capture.shape === modelData.id
                onClicked: root.capture.setShape(modelData.id)
            }
        }
        Repeater {
            model: [{id:"file",label:"Save"},{id:"clipboard",label:"Copy"},{id:"editor",label:"Annotate"},{id:"text",label:"OCR"}].filter(x => root.capture.offers(x.id))
            UI.Button {
                appearance: root.appearance
                required property var modelData
                text: modelData.label
                checked: root.capture.to === modelData.id
                onClicked: root.capture.to = modelData.id
            }
        }
    }
}
