import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

Row {
    id: tabs
    property var labels: []
    property int currentIndex: 0
    spacing: Style.gap
    C.ButtonGroup { id: group; exclusive: true }
    Repeater {
        model: tabs.labels
        Button {
            required property string modelData
            required property int index
            text: modelData
            C.ButtonGroup.group: group
            checkable: true
            checked: tabs.currentIndex === index
            onClicked: tabs.currentIndex = index
        }
    }
}
