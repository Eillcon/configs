import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.TextField {
    id: control
    property bool invalidValue: false
    property var appearance: Settings.appearance
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    padding: tokens.padding
    font.family: tokens.fontFamily
    font.pointSize: tokens.terminalFontSize
    color: colors.text
    placeholderTextColor: colors.textMuted
    selectionColor: colors.accent
    selectedTextColor: colors.accentText
    background: Surface {
        animationDuration:control.tokens.animationMs
        radius: control.tokens.radius
        border.width: control.tokens.borderWidth
        color: Qt.alpha(control.colors.surface, control.tokens.backgroundOpacity)
        border.color: control.invalidValue ? control.colors.red : control.activeFocus ? control.colors.accent : control.colors.border
    }
}
