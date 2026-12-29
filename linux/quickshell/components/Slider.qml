import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Slider {
    id: control
    property var appearance: Settings.appearance
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    implicitWidth: 180
    implicitHeight: appearance.recoveryChrome ? Math.max(20, tokens.terminalFontSize + tokens.padding) : Style.control
    background: Progress {
        appearance: control.appearance
        x: control.leftPadding
        y: (control.height - height) / 2
        width: control.availableWidth
        height: implicitHeight
        value: control.position
        reversed: control.mirrored
    }
    handle: Rectangle {
        implicitWidth: control.tokens.padding + 5
        implicitHeight: implicitWidth
        radius: width / 2
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: (control.height - height) / 2
        color: control.visualFocus || control.pressed ? control.colors.text : control.colors.accent
    }
}
