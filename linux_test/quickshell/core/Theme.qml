pragma Singleton
import QtQuick

QtObject {
    function forComponent(name: string): var { return Settings.componentStyle(name).colors }
    readonly property string name: Settings.appearance.theme
    readonly property var colors: Settings.appearance.colors
    readonly property color accent: colors.accent
    readonly property color ink: colors.text
    readonly property color muted: colors.textMuted
    readonly property color surface: colors.surface
    readonly property color hover: colors.surfaceHover
    readonly property color border: colors.border
    readonly property color glass: Qt.alpha(surface, Style.tokens.backgroundOpacity)
}
