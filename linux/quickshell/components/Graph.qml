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
        if (samples.length < 2 || width <= 2 || height <= 2) return
        ctx.strokeStyle = stroke
        ctx.lineWidth = 2
        const inset = ctx.lineWidth / 2
        ctx.beginPath()
        samples.forEach((value, i) => {
            const x = inset + i * (width - 2 * inset) / (samples.length - 1)
            const y = height - inset - (Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : 0) * (height - 2 * inset)
            if (i === 0) ctx.moveTo(x, y)
            else ctx.lineTo(x, y)
        })
        ctx.stroke()
    }
}
