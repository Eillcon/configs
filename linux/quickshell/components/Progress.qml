import QtQuick
import "../core"

Rectangle {
    id: track
    property var appearance: Settings.appearance
    property real value: 0
    property bool reversed: false
    implicitWidth: 140
    implicitHeight: appearance.recoveryChrome ? Math.max(2, Math.round(appearance.style.padding / 2)) : Style.gap
    radius: appearance.style.radius
    color: appearance.colors.surfaceHover
    Rectangle {
        width: track.width * (Number.isFinite(track.value) ? Math.max(0, Math.min(1, track.value)) : 0)
        x: track.reversed ? track.width - width : 0
        height: track.height
        radius: track.radius
        color: track.appearance.colors.accent
    }
}
