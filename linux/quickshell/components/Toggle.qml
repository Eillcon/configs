import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Switch {
    id: control
    padding: 0
    spacing: Style.padding
    indicator: Surface {
        implicitWidth: Style.control + Style.padding
        implicitHeight: Math.round(Style.control * 0.63)
        y: (control.height - height) / 2
        radius: height / 2
        color: control.checked ? Theme.accent : Theme.hover
        border.color: control.visualFocus ? Theme.ink : Theme.border
        Rectangle {
            width: parent.height - 6
            height: width
            radius: width / 2
            y: 3
            x: control.checked ? parent.width - width - 3 : 3
            color: control.checked ? Theme.colors.accentText : Theme.ink
            Behavior on x { NumberAnimation { duration: Motion.duration; easing.type: Motion.curve } }
        }
    }
    contentItem: DesktopText {
        leftPadding: control.indicator.width + control.spacing
        text: control.text
    }
}
