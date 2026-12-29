import QtQuick
import QtQuick.Layouts
import "../components" as UI

ColumnLayout {
    id: root
    required property var profile
    property var swatches: ({})
    property color selectedColour: profile.colors.accent
    signal chosen(string value)
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    property real hue: Math.max(0, selectedColour.hsvHue)
    property real saturation: selectedColour.hsvSaturation
    property real brightness: selectedColour.hsvValue
    function publish() {
        const c = Qt.hsva(hue, saturation, brightness, 1)
        chosen(String(c))
    }
    onSelectedColourChanged: {
        if (selectedColour.hsvHue >= 0) hue = selectedColour.hsvHue
        saturation = selectedColour.hsvSaturation
        brightness = selectedColour.hsvValue
    }
    spacing: Math.max(2, tokens.padding / 2)
    Flow {
        Layout.fillWidth: true
        spacing: root.spacing
        Repeater {
            model: [...new Set(Object.values(root.swatches))]
            Rectangle {
                required property string modelData
                width: root.tokens.terminalFontSize * 2.5
                height: width
                radius: root.tokens.radius
                border.width: 2
                border.color: modelData.toLowerCase() === String(root.selectedColour).toLowerCase() ? root.colors.text : root.colors.border
                color: modelData
                TapHandler { onTapped: root.chosen(modelData) }
                HoverHandler { id: hover }
                UI.ThemeTooltip { appearance: root.profile; visible: hover.hovered; text: modelData }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: root.tokens.terminalFontSize * 8
        radius: root.tokens.radius
        border.color: root.colors.border
        border.width: 1
        clip: true
        color: Qt.hsva(root.hue, 1, 1, 1)
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "white" }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: "black" }
            }
        }
        Rectangle {
            width: 12; height: 12; radius: 6
            x: Math.max(0, Math.min(parent.width-width, root.saturation * parent.width - width/2))
            y: Math.max(0, Math.min(parent.height-height, (1-root.brightness) * parent.height - height/2))
            border.width: 2; border.color: "white"; color: root.selectedColour
        }
        MouseArea {
            anchors.fill: parent
            function selectAt(x,y) {
                root.saturation = Math.max(0, Math.min(1, x/width))
                root.brightness = 1-Math.max(0, Math.min(1, y/height))
                root.publish()
            }
            onPressed: mouse => selectAt(mouse.x,mouse.y)
            onPositionChanged: mouse => { if (pressed) selectAt(mouse.x,mouse.y) }
        }
    }
    UI.Slider {
        Layout.fillWidth: true
        appearance: root.profile
        from: 0; to: 1; stepSize: 0.001
        value: root.hue
        onMoved: { root.hue = value; root.publish() }
        background: Rectangle {
            x: parent.leftPadding; width: parent.availableWidth
            y: (parent.height-height)/2; height: 8; radius: 4
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "red" }
                GradientStop { position: 1/6; color: "yellow" }
                GradientStop { position: 2/6; color: "lime" }
                GradientStop { position: 3/6; color: "cyan" }
                GradientStop { position: 4/6; color: "blue" }
                GradientStop { position: 5/6; color: "magenta" }
                GradientStop { position: 1; color: "red" }
            }
        }
    }
}
