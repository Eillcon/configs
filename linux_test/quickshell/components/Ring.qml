import QtQuick
import "../core"

Canvas {
    property real value: 0
    property color stroke: Theme.accent
    property color track: Theme.hover
    implicitWidth: 36
    implicitHeight: 36
    onValueChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onTrackChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.lineWidth = 3
        const r = Math.max(0, Math.min(width, height) / 2 - 2)
        for (let i = 0; i < 2; i++) {
            ctx.beginPath()
            ctx.strokeStyle = i ? stroke : track
            const fraction = i ? (Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : 0) : 1
            ctx.arc(width / 2, height / 2, r, -Math.PI / 2, Math.PI * (2 * fraction - 0.5))
            ctx.stroke()
        }
    }
}
