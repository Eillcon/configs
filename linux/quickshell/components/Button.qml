import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Button {
    id: control
    property var appearance: Settings.appearance
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    property bool accented: false
    readonly property bool accentActive: accented || checked || down
    readonly property color fillColor: accentActive ? (accented && hovered && enabled ? colors.accentHover : colors.accent) :
        hovered ? (Settings.appearance.overrides?.components?.hover?.colors?.includes("surfaceHover") ? Settings.componentStyle("hover").colors.surfaceHover : colors.surfaceHover) : colors.surface
    readonly property color labelColor: accentActive ? colors.accentText : colors.text
    property int alignment: Qt.AlignHCenter
    hoverEnabled: true
    padding: tokens.padding
    implicitHeight: Math.round(tokens.terminalFontSize * 1.5 + padding * 2)
    opacity: enabled ? 1 : 0.5
    background: Surface {
        animationDuration:control.tokens.animationMs
        radius: control.hovered && !control.appearance.recoveryChrome && Settings.appearance.components.hover ? Settings.componentStyle("hover").style.radius : control.tokens.radius
        border.width: control.tokens.borderWidth
        color: control.fillColor
        border.color: control.visualFocus || control.accented ? control.colors.accent : control.colors.border
    }
    contentItem: DesktopText {
        text: control.text
        font.family: control.tokens.fontFamily
        font.pixelSize: control.tokens.terminalFontSize
        horizontalAlignment: control.alignment
        color: control.labelColor
    }
}
