import QtQuick
import "../core"

Row {
    id: spectrum
    property var levels: []
    spacing: 2
    height: 32
    Repeater {
        model: spectrum.levels
        Rectangle {
            required property real modelData
            width: 3
            height: Math.max(1, spectrum.height * Math.min(1, modelData))
            y: (spectrum.height - height) / 2
            color: Theme.accent
            radius: Style.radius
        }
    }
}
