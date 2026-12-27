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
            height: Math.max(1, spectrum.height * (Number.isFinite(modelData) ? Math.max(0, Math.min(1, modelData)) : 0))
            y: (spectrum.height - height) / 2
            color: Theme.accent
            radius: Style.radius
        }
    }
}
