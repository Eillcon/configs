import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: surface
    property bool dismissOnOutside: false
    signal outsideDismissed()
    property bool regrabAfterDismiss: false
    property bool rearming: false
    Timer { id: rearm; interval: 50; onTriggered: surface.rearming=false }
    HyprlandFocusGrab {
        active: surface.visible && surface.dismissOnOutside && !surface.rearming
        windows: [surface]
        onCleared: { surface.outsideDismissed(); if (surface.regrabAfterDismiss) { surface.rearming=true; rearm.restart() } }
    }
    visible: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "personal-surface"
    WlrLayershell.layer: WlrLayer.Overlay
}
