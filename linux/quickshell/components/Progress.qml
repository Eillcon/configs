import QtQuick
import "../core"

Rectangle {
    id: track
    property real value: 0
    implicitWidth: 140
    implicitHeight: Style.gap
    radius: Style.radius
    color: Theme.hover
    Rectangle {
        width: track.width * Math.max(0, Math.min(1, track.value))
        height: track.height
        radius: track.radius
        color: Theme.accent
    }
}
