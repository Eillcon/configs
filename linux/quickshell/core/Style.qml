pragma Singleton
import QtQuick

QtObject {
    function forComponent(name: string): var { return Settings.componentStyle(name).style }
    readonly property var tokens: Settings.appearance.style
    readonly property int padding: tokens.padding
    readonly property int radius: tokens.radius
    readonly property int border: tokens.borderWidth
    readonly property int gap: Math.max(2, Math.round(padding / 2))
    readonly property string family: tokens.fontFamily
    readonly property int size: tokens.terminalFontSize
    readonly property int control: Math.round(size * 1.5 + padding * 2)
}
