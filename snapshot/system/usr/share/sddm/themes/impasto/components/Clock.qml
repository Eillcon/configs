
import QtQuick
import "."

Item {
    id: root
    property date now: new Date()

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: -35

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(root.now, "HH:mm")
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fontSizeClock
            font.weight: Font.Bold
            color: Theme.text
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(root.now, "dddd, d MMMM")
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fontSizeDate
            font.weight: Font.DemiBold
            color: Theme.text
            opacity: 0.92
        }
    }
}
