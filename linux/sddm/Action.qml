import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    required property var tokens
    required property var colors
    hoverEnabled: true
    implicitHeight: Math.max(32, tokens.terminalFontSize + 2 * tokens.padding)
    font.family: tokens.fontFamily
    font.pixelSize: Math.max(11, tokens.terminalFontSize)
    leftPadding: tokens.padding
    rightPadding: tokens.padding
    contentItem: Text {
        text: control.text
        font: control.font
        color: control.enabled ? control.colors.text : control.colors.textMuted
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: control.tokens.radius
        color: control.hovered || control.activeFocus || control.down ? control.colors.surfaceHover : "transparent"
        border.width: control.activeFocus ? Math.max(1, control.tokens.borderWidth) : 0
        border.color: control.colors.accent
    }
}
