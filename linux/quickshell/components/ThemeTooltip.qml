import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.ToolTip {
    id: control
    property var appearance: Settings.componentStyle("tooltip")
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    delay: 500
    padding: tokens.padding
    font.family: tokens.fontFamily
    font.pixelSize: tokens.terminalFontSize
    contentItem: Text {
        text: control.text
        width: control.appearance.recoveryChrome ? Math.min(implicitWidth, 300) : implicitWidth
        wrapMode: control.appearance.recoveryChrome ? Text.WordWrap : Text.NoWrap
        font: control.font
        color: control.colors.text
    }
    background: Rectangle {
        radius: control.tokens.radius
        color: Qt.alpha(control.colors.background, control.tokens.backgroundOpacity)
        border.color: control.colors.border
        border.width: control.tokens.borderWidth
    }
}
