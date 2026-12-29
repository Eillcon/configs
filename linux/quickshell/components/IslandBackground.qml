import QtQuick
import QtQuick.Shapes

// Shared silhouette for the launcher, resting island and settings expansion.
// The concave top fillets extend beyond the body; callers reserve that space.
Item {
    id: root
    required property color fill
    required property real corner
    required property real notchRadius
    property real outlineWidth: 0
    property color outlineColor: "transparent"
    readonly property real filletSize: Math.max(0,Math.min(notchRadius,corner,height/2))
    Rectangle {
        anchors.fill: parent
        radius: Math.min(root.corner,root.height/2)
        topLeftRadius: 0
        topRightRadius: 0
        color: root.fill
        border.width: Math.min(root.height/2,root.outlineWidth)
        border.color: root.outlineColor
    }
    Repeater {
        model: [false,true]
        Shape {
            id: fillet
            required property bool modelData
            visible: root.filletSize>0
            width: root.filletSize
            height: width
            x: modelData ? root.width : -width
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: root.fill
                startX: fillet.modelData ? 0 : fillet.width
                startY: 0
                PathLine { x: fillet.modelData ? fillet.width : 0; y: 0 }
                PathArc { radiusX:fillet.width; radiusY:fillet.height; direction:fillet.modelData ? PathArc.Counterclockwise : PathArc.Clockwise; x:fillet.modelData ? 0 : fillet.width; y:fillet.height }
                PathLine { x:fillet.modelData ? 0 : fillet.width; y:0 }
            }
        }
    }
}
