pragma Singleton
import QtQuick

QtObject {
    readonly property int duration: Style.tokens.animationMs
    readonly property int curve: Easing.OutQuint
}
