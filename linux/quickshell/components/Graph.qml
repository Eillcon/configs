import QtQuick
import "../core"

Canvas {
    property var samples: []
    property color stroke: Theme.accent
    implicitWidth: 140
    implicitHeight: 44
    onSamplesChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (samples.length < 2) return
        ctx.strokeStyle = stroke
        ctx.lineWidth = 2
        ctx.beginPath()
        samples.forEach((value, i) => {
            const x = i * width / (samples.length - 1)
            const y = height - (Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : 0) * height
            if (i === 0) ctx.moveTo(x, y)
            else ctx.lineTo(x, y)
        })
        ctx.stroke()
    }
}
