import QtQuick
import "../core"
import "../components" as UI

Rectangle {
    id: root
    required property var capture
    implicitWidth: row.implicitWidth + 16
    implicitHeight: 52
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: Theme.surface
    border.color: Theme.border
    MouseArea { anchors.fill: parent }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Repeater {
            model: [{id:"region",label:"Region"},{id:"window",label:"Window"},{id:"screen",label:"Screen"}]
            UI.Button {
                required property var modelData
                text: modelData.label
                checked: root.capture.shape === modelData.id
                onClicked: root.capture.setShape(modelData.id)
            }
        }
        Repeater {
            model: [{id:"file",label:"Save"},{id:"clipboard",label:"Copy"},{id:"editor",label:"Annotate"},{id:"text",label:"OCR"}].filter(x => root.capture.offers(x.id))
            UI.Button {
                required property var modelData
                text: modelData.label
                checked: root.capture.to === modelData.id
                onClicked: root.capture.to = modelData.id
            }
        }
    }
}
