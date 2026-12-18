import QtQuick
import "../core"

Row {
    id: tabs
    property var labels: []
    property int currentIndex: 0
    spacing: Style.gap
    Repeater {
        model: tabs.labels
        Button {
            required property string modelData
            required property int index
            text: modelData
            checked: tabs.currentIndex === index
            onClicked: tabs.currentIndex = index
        }
    }
}
