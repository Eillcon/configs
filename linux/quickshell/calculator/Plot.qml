import QtQuick
Item {
    id: root
    required property var curves
    required property var colors
    property var hiddenCurves: ({})
    readonly property var palette: [colors.accent, colors.blue, colors.green, colors.yellow, colors.red]
    onHiddenCurvesChanged: canvas.requestPaint()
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
        anchors.left: legend.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const scale = Math.min(width,height)/20 * root.zoom
            const ox = width/2 + root.panX, oy = height/2 + root.panY
            c.strokeStyle = root.colors.border
            c.lineWidth = 1
            const raw = 55/scale
            const base = Math.pow(10, Math.floor(Math.log10(raw)))
            const step = base * (raw/base <= 2 ? 2 : raw/base <= 5 ? 5 : 10)
            const grid = step * scale
            c.beginPath()
            for (let x = ((ox % grid)+grid)%grid; x < width; x+=grid) { c.moveTo(x,0); c.lineTo(x,height) }
            for (let y = ((oy % grid)+grid)%grid; y < height; y+=grid) { c.moveTo(0,y); c.lineTo(width,y) }
            c.stroke()
            c.strokeStyle = root.colors.textMuted
            c.beginPath(); c.moveTo(0,oy); c.lineTo(width,oy); c.moveTo(ox,0); c.lineTo(ox,height); c.stroke()
            c.fillStyle = root.colors.textMuted
            c.font = "11px sans-serif"
            for (let x = ((ox % grid)+grid)%grid; x < width; x+=grid) {
                const n=(x-ox)/scale
                c.fillText(Number(n.toPrecision(3)).toString(),x+3,Math.max(12,Math.min(height-3,oy+13)))
            }
            for (let y = ((oy % grid)+grid)%grid; y < height; y+=grid) {
                const n=(oy-y)/scale
                if (Math.abs(n)>step/100) c.fillText(Number(n.toPrecision(3)).toString(),Math.max(2,Math.min(width-35,ox+4)),y-3)
            }
            const palette = root.palette
            for (let i=0;i<root.curves.length;i++) {
                if (root.hiddenCurves[i]) continue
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
    Column {
        id: legend
        width: Math.min(150,root.width*0.32)
        anchors.left: parent.left
        anchors.top: parent.top
        spacing: 8
        Repeater {
            model: root.curves
            delegate: Row {
                required property var modelData
                required property int index
                width: legend.width
                spacing: 6
                Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: root.palette[index%root.palette.length]; opacity: root.hiddenCurves[index] ? 0.3 : 1 }
                Text { width: parent.width-20; elide: Text.ElideRight; text: modelData.label; color: root.colors.text; opacity: root.hiddenCurves[index] ? 0.4 : 1 }
                TapHandler { onTapped: { const next=Object.assign({},root.hiddenCurves); next[index]=!next[index]; root.hiddenCurves=next } }
            }
        }
        Text {
            text: "Reset view"
            color: root.colors.accent
            TapHandler { onTapped: { root.zoom=1; root.panX=0; root.panY=0 } }
        }
    }
    MouseArea {
        anchors.fill: canvas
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
