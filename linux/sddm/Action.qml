import QtQuick
import QtQuick.Controls.Basic

Button {
    id: control
    required property var tokens
    required property var colors
    property string actionLabel: ""
    property bool confirming: false
    Accessible.name: actionLabel
    ToolTip.visible: hovered || confirming
    ToolTip.text: confirming ? "Confirm " + actionLabel.toLowerCase() : actionLabel
    hoverEnabled: true
    implicitWidth: implicitHeight
    implicitHeight: Math.max(32, tokens.terminalFontSize + 2 * tokens.padding)
    font.family: tokens.fontMono
    font.pixelSize: Math.max(16, tokens.terminalFontSize * 1.5)
    leftPadding: tokens.padding
    rightPadding: tokens.padding
    contentItem: Text {
        text: control.text
        font: control.font
        color: control.confirming ? control.colors.accent : control.enabled ? control.colors.text : control.colors.textMuted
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
