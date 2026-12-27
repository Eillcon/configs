import QtQuick
import "../core"

Rectangle {
    id: track
    property real value: 0
    property bool reversed: false
    implicitWidth: 140
    implicitHeight: Style.gap
    radius: Style.radius
    color: Theme.hover
    Rectangle {
        width: track.width * (Number.isFinite(track.value) ? Math.max(0, Math.min(1, track.value)) : 0)
        x: track.reversed ? track.width - width : 0
        height: track.height
        radius: track.radius
        color: Theme.accent
    }
}
