import QtQuick
import QtQuick.Effects

// The lock and greeter own an opaque wallpaper surface, not a compositor layer.
// Sample only that wallpaper (including its dim layer), never the password or
// other foreground content. A bounded, padded sample avoids edge blur seams.
Item {
    id: root
    required property Item backdrop
    required property real backdropX
    required property real backdropY
    required property color tint
    required property bool blurEnabled
    required property real blurSize
    required property real blurPasses
    required property int animationMs
    property bool shown: false

    // Match the theme controls; Qt's blur kernel differs from Hyprland's.
    readonly property real blurRadius: Math.max(1, Math.min(64, blurSize * Math.sqrt(blurPasses)))
    readonly property int kernelSize: Math.min(64, Math.max(8, Math.ceil(blurRadius / 8) * 8))
    readonly property int margin: kernelSize

    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: root.animationMs; easing.type: Easing.OutQuint } }

    Loader {
        anchors.fill: parent
        // No effect texture while the empty password pill is hidden or blur is off.
        active: root.blurEnabled && (root.shown || root.opacity > 0)
        sourceComponent: Item {
            ShaderEffectSource {
                id: sample
                visible: false
                width: root.width + 2 * root.margin
                height: root.height + 2 * root.margin
                sourceItem: root.backdrop
                sourceRect: Qt.rect(root.backdropX - root.margin, root.backdropY - root.margin,
                                    width, height)
                hideSource: false
                live: true
                smooth: true
            }
            Item {
                id: mask
                visible: false
                width: sample.width
                height: sample.height
                layer.enabled: true
                Rectangle {
                    anchors.centerIn: parent
                    width: root.width
                    height: root.height
                    radius: height / 2
                    color: "white"
                    antialiasing: true
                }
            }
            MultiEffect {
                x: -root.margin
                y: -root.margin
                width: sample.width
                height: sample.height
                source: sample
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: root.kernelSize
                blur: root.blurRadius / root.kernelSize
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 0.5
            }
        }
    }
    // Also provides the matching translucent surface on the software/no-blur path.
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.tint
        antialiasing: true
    }
}
