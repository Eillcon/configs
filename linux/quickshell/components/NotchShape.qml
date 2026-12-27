import QtQuick
import "../core"

Canvas {
    property color fill: Theme.glass
    property real corner: Style.radius + Style.padding
    implicitWidth: 180
    implicitHeight: Style.control
    onCornerChanged: requestPaint()
    onFillChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        const r = Math.min(corner, height / 2, width / 4)
        ctx.clearRect(0, 0, width, height)
        ctx.fillStyle = fill
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.quadraticCurveTo(r, 0, r, r)
        ctx.lineTo(r, height - r)
        ctx.quadraticCurveTo(r, height, 2*r, height)
        ctx.lineTo(width-2*r, height)
        ctx.quadraticCurveTo(width-r, height, width-r, height-r)
        ctx.lineTo(width-r, r)
        ctx.quadraticCurveTo(width-r, 0, width, 0)
        ctx.closePath()
        ctx.fill()
    }
}
