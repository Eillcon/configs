import QtQuick
import "../core"

Button {
    id: row
    width: parent ? parent.width : implicitWidth
    alignment: Qt.AlignLeft
    property string shortcutText: text
    property string detailText: ""
    Accessible.name: text
    contentItem: Item {
        implicitWidth: shortcut.implicitWidth + (row.detailText ? Style.gap + detail.implicitWidth : 0)
        implicitHeight: Math.max(shortcut.implicitHeight, detail.implicitHeight)
        DesktopText {
            id: shortcut
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: row.detailText ? Math.max(0, (parent.width - Style.gap) / 2) : parent.width
            text: row.shortcutText
            color: row.down || row.checked ? Theme.colors.accentText : Theme.ink
        }
        DesktopText {
            id: detail
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.width - shortcut.width - Style.gap)
            horizontalAlignment: Text.AlignRight
            text: row.detailText
            color: shortcut.color
        }
    }
}
