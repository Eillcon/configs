import QtQuick
import "../core"

// The resting clock face. No simulated activity indicators.
Item {
    id: root
    required property date clock
    property string layoutName: ""
    property bool expanded: false
    property bool recording: false
    property string elapsedLabel: "00:00"
    signal stopRecording()
    readonly property var profile: Settings.componentStyle("island")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property bool custom: !!Settings.appearance.components.island
    readonly property real corner: Math.min(height / 2, custom ? tokens.radius : Settings.panel.height / 2)
    readonly property real opacityValue: custom ? tokens.backgroundOpacity : Settings.panel.opacity

    Rectangle {
        anchors.fill: parent
        radius: root.corner
        topLeftRadius: 0
        topRightRadius: 0
        color: Qt.alpha(root.colors.background, root.opacityValue)
    }
    // Small outward concave fillets join the attached island to the top edge.
    // Only redraw when geometry or theme changes, never per frame.
    Repeater {
        model: [false, true]
        Canvas {
            required property bool modelData
            width: Math.min(Settings.panel.notchRadius, root.corner)
            height: width
            x: modelData ? root.width : -width
            property color ground: Qt.alpha(root.colors.background, root.opacityValue)
            onGroundChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (width <= 0 || height <= 0) return
                ctx.fillStyle = ground
                ctx.beginPath()
                if (!modelData) {
                    ctx.moveTo(0, 0)
                    ctx.lineTo(width, 0)
                    ctx.lineTo(width, height)
                    ctx.quadraticCurveTo(width, 0, 0, 0)
                } else {
                    ctx.moveTo(0, 0)
                    ctx.lineTo(width, 0)
                    ctx.quadraticCurveTo(0, 0, 0, height)
                }
                ctx.closePath()
                ctx.fill()
            }
        }
    }
    Row {
        id: clockRow
        anchors.centerIn: parent
        opacity: !root.expanded && !root.recording ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Motion.duration; easing.type: Motion.curve } }
        spacing: Settings.panel.spacing
        Text {
            id: layoutLabel
            anchors.verticalCenter: parent.verticalCenter
            visible: root.layoutName.length > 0
            text: root.layoutName.charAt(0).toUpperCase() + root.layoutName.slice(1)
            font.family: root.tokens.fontFamily
            font.pixelSize: Settings.panel.dateFontPixels
            color: root.colors.accent
        }
        Text {
            id: timeLabel
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(root.clock, Settings.panel.clockFormat)
            font.family: root.tokens.fontFamily
            font.pixelSize: root.custom ? Math.min(root.height - 2, root.tokens.terminalFontSize * 1.3) : Settings.panel.clockFontPixels
            font.weight: Font.DemiBold
            color: root.colors.text
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: timeLabel.implicitWidth + clockRow.spacing + implicitWidth + (layoutLabel.visible ? layoutLabel.implicitWidth + clockRow.spacing : 0) <= root.width - 8
            text: Qt.formatDateTime(root.clock, Settings.panel.dateFormat)
            font.family: root.tokens.fontFamily
            font.pixelSize: root.custom ? Math.min(root.height - 2, root.tokens.terminalFontSize) : Settings.panel.dateFontPixels
            color: root.colors.textMuted
        }
    }
    Row {
        anchors.centerIn: parent
        opacity: root.recording && !root.expanded ? 1 : 0
        visible: opacity > 0
        enabled: !root.expanded
        Behavior on opacity { NumberAnimation { duration: Motion.duration; easing.type: Motion.curve } }
        spacing: Settings.panel.spacing
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(6, Settings.panel.workspaceDot)
            height: width
            radius: width / 2
            color: root.colors.red
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.elapsedLabel
            font.family: root.tokens.fontMono
            font.pixelSize: Settings.panel.clockFontPixels
            font.weight: Font.DemiBold
            color: root.colors.text
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰓛"
            font.family: root.tokens.fontMono
            font.pixelSize: Settings.panel.clockFontPixels
            color: stopPointer.containsMouse ? root.colors.accent : root.colors.textMuted
            MouseArea {
                id: stopPointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.stopRecording()
            }
        }
    }
}
