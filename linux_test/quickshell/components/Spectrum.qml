import QtQuick
import "../core"

Item {
    id: spectrum
    property var levels: []
    implicitWidth: 140
    implicitHeight: 32
    readonly property int count: levels.length
    readonly property real gap: count > 0 ? Math.min(Style.gap, width / (count * 3)) : 0
    readonly property real barWidth: count > 0 ? Math.max(0, (width - gap * (count - 1)) / count) : 0
    Row {
        anchors.fill: parent
        spacing: spectrum.gap
        Repeater {
            model: spectrum.levels
            Rectangle {
                required property real modelData
                width: spectrum.barWidth
                height: Math.min(spectrum.height, Math.max(1, spectrum.height * (Number.isFinite(modelData) ? Math.max(0, Math.min(1, modelData)) : 0)))
                y: (spectrum.height - height) / 2
                color: Theme.accent
                radius: Math.min(Style.radius, width / 2, height / 2)
            }
        }
    }
}
