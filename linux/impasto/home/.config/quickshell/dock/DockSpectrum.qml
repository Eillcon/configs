// Centre-growing spectrum, adapted from linux/quickshell/components/Spectrum.qml.
// Shares Impasto's CavaService; no additional analyser process.
import QtQuick
import "../theme"
import "../services"

Item {
    id: root
    required property bool vertical

    Component.onCompleted: CavaService.subscribe()
    Component.onDestruction: CavaService.release()

    Item {
        id: bars
        anchors.centerIn: parent
        width: root.vertical ? root.height : root.width
        height: root.vertical ? root.width : root.height
        rotation: root.vertical ? 90 : 0
        readonly property int count: 16
        readonly property real gap: Math.min(Theme.dockGap, width / (count * 3))
        readonly property real barWidth: Math.max(0, (width - gap * (count - 1)) / count)

        Row {
            anchors.fill: parent
            spacing: bars.gap
            Repeater {
                model: bars.count
                Rectangle {
                    required property int index
                    // Average equal groups of the shared 64-band analyser.
                    readonly property real level: {
                        const step = CavaService.bandCount / bars.count
                        let sum = 0
                        for (let i = 0; i < step; i++)
                            sum += CavaService.bands[index * step + i] ?? 0
                        return Math.max(0, Math.min(1, sum / step))
                    }
                    width: bars.barWidth
                    height: Math.min(bars.height, Math.max(1, bars.height * level))
                    y: (bars.height - height) / 2
                    radius: Math.min(Theme.radiusSmall, width / 2, height / 2)
                    color: Theme.accent
                }
            }
        }
    }
}
