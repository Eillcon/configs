import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Switch {
    id: control
    property var appearance: Settings.appearance
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    readonly property int controlSize: Math.round(tokens.terminalFontSize * 1.5 + tokens.padding * 2)
    padding: 0
    spacing: control.tokens.padding
    indicator: Surface {
        animationDuration:control.tokens.animationMs
        implicitWidth: control.controlSize + control.tokens.padding
        implicitHeight: Math.round(control.controlSize * 0.63)
        y: (control.height - height) / 2
        radius: height / 2
        color: control.checked ? control.colors.accent : control.colors.surfaceHover
        border.color: control.visualFocus ? control.colors.text : control.colors.border
        Rectangle {
            width: parent.height - 6
            height: width
            radius: width / 2
            y: 3
            x: control.checked ? parent.width - width - 3 : 3
            color: control.checked ? control.colors.accentText : control.colors.text
            Behavior on x { NumberAnimation { duration: control.tokens.animationMs; easing.type: Motion.curve } }
        }
    }
    contentItem: DesktopText {
        font.family: control.tokens.fontFamily
        font.pixelSize: control.tokens.terminalFontSize
        color: control.colors.text
        leftPadding: control.indicator.width + control.spacing
        text: control.text
    }
}
