import QtQuick
import "../core"

Rectangle {
    color: Theme.glass
    radius: Style.radius
    border.width: Style.border
    border.color: Theme.border
    Behavior on color { ColorAnimation { duration: Motion.duration } }
}
