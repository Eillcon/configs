import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Slider {
    id: control
    implicitWidth: 180
    implicitHeight: Style.control
    background: Progress {
        x: control.leftPadding
        y: (control.height - height) / 2
        width: control.availableWidth
        height: implicitHeight
        value: control.position
        reversed: control.mirrored
    }
    handle: Rectangle {
        implicitWidth: Style.padding + 5
        implicitHeight: implicitWidth
        radius: width / 2
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: (control.height - height) / 2
        color: control.visualFocus || control.pressed ? Theme.ink : Theme.accent
    }
}
