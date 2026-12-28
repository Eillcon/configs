import QtQuick
Item {
    id: root
    required property var curves
    required property var colors
    property real zoom: 1
    property real panX: 0
    property real panY: 0
    property real lastX: 0
    property real lastY: 0
    onCurvesChanged: canvas.requestPaint()
    onColorsChanged: canvas.requestPaint()
    onZoomChanged: canvas.requestPaint()
    onPanXChanged: canvas.requestPaint()
    onPanYChanged: canvas.requestPaint()
    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const scale = Math.min(width,height)/20 * root.zoom
            const ox = width/2 + root.panX, oy = height/2 + root.panY
            c.strokeStyle = root.colors.border
            c.lineWidth = 1
            const step = Math.pow(10, Math.floor(Math.log10(45/scale)))
            const grid = step * scale
            c.beginPath()
            for (let x = ((ox % grid)+grid)%grid; x < width; x+=grid) { c.moveTo(x,0); c.lineTo(x,height) }
            for (let y = ((oy % grid)+grid)%grid; y < height; y+=grid) { c.moveTo(0,y); c.lineTo(width,y) }
            c.stroke()
            c.strokeStyle = root.colors.textMuted
            c.beginPath(); c.moveTo(0,oy); c.lineTo(width,oy); c.moveTo(ox,0); c.lineTo(ox,height); c.stroke()
            const palette = [root.colors.accent,root.colors.blue,root.colors.green,root.colors.yellow,root.colors.red]
            for (let i=0;i<root.curves.length;i++) {
                c.strokeStyle = palette[i%palette.length]
                c.lineWidth = 2
                c.beginPath()
                let prev = null
                for (const p of root.curves[i].points) {
                    if (!p) { prev=null; continue }
                    const px=ox+p[0]*scale, py=oy-p[1]*scale
                    if (!prev || Math.abs(py-prev[1])>height*2) c.moveTo(px,py)
                    else c.lineTo(px,py)
                    prev=[px,py]
                }
                c.stroke()
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onPressed: m => { root.lastX=m.x; root.lastY=m.y }
        onPositionChanged: m => {
            if (!pressed) return
            root.panX+=m.x-root.lastX; root.panY+=m.y-root.lastY
            root.lastX=m.x; root.lastY=m.y
        }
        onWheel: w => root.zoom=Math.max(0.25,Math.min(20,root.zoom*Math.pow(1.15,w.angleDelta.y/120)))
        onDoubleClicked: { root.zoom=1; root.panX=0; root.panY=0 }
    }
}
