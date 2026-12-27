import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Button {
    id: control
    property int alignment: Qt.AlignHCenter
    hoverEnabled: true
    padding: Style.padding
    implicitHeight: Style.control
    opacity: enabled ? 1 : 0.5
    background: Surface {
        color: control.down || control.checked ? Theme.accent : control.hovered ? Theme.hover : Theme.surface
        border.color: control.visualFocus ? Theme.accent : Theme.border
    }
    contentItem: DesktopText {
        text: control.text
        horizontalAlignment: control.alignment
        color: control.down || control.checked ? Theme.colors.accentText : Theme.ink
    }
}
