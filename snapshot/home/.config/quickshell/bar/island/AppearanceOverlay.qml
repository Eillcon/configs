import QtQuick
import Quickshell
import Quickshell.Wayland

import "../../theme"

PanelWindow {
    id: root

    property bool shown: false

    visible: shown
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "impasto-appearance"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function navigate(delta: int): void {
        if (root.shown && picker.item)
            picker.item.stepWallpaper(delta)
    }

    function confirm(): void {
        if (root.shown && picker.item)
            picker.item.apply()
    }

    function toggle(): void {
        root.shown = !root.shown
    }

    Rectangle {
        anchors.fill: parent
        radius: 2
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: picker.item?.apply()
        }

        Loader {
            id: picker
            anchors.centerIn: parent
            width: parent.width - 40
            height: 440

            active: root.shown

            sourceComponent: AppearancePanel {
                page: "wallpaper"
                monitorAspectRatio: root.screen
                    ? root.screen.width / root.screen.height
                    : 16 / 9
                onClosed: root.shown = false
            }

            onLoaded: item.forceActiveFocus()
        }
    }
}
