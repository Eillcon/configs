import QtQuick
import "../core"

Rectangle {
    property int animationDuration: Motion.duration
    color: Theme.glass
    radius: Style.radius
    border.width: Style.border
    border.color: Theme.border
    Behavior on color { ColorAnimation { duration: animationDuration } }
}
