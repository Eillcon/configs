import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Button {
    id: control
    property var appearance: Settings.appearance
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    property int alignment: Qt.AlignHCenter
    hoverEnabled: true
    padding: tokens.padding
    implicitHeight: Math.round(tokens.terminalFontSize * 1.5 + padding * 2)
    opacity: enabled ? 1 : 0.5
    background: Surface {
        animationDuration:control.tokens.animationMs
        radius: control.hovered && !control.appearance.recoveryChrome && Settings.appearance.components.hover ? Settings.componentStyle("hover").style.radius : control.tokens.radius
        border.width: control.tokens.borderWidth
        color: control.down || control.checked ? control.colors.accent : control.hovered ? (control.appearance.recoveryChrome ? control.colors.surfaceHover : Settings.componentStyle("hover").colors.surfaceHover) : control.colors.surface
        border.color: control.visualFocus ? control.colors.accent : control.colors.border
    }
    contentItem: DesktopText {
        text: control.text
        font.family: control.tokens.fontFamily
        font.pixelSize: control.tokens.terminalFontSize
        horizontalAlignment: control.alignment
        color: control.down || control.checked ? control.colors.accentText : control.colors.text
    }
}
