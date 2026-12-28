import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: surface
    property bool dismissOnOutside: false
    signal outsideDismissed()
    HyprlandFocusGrab {
        active: surface.visible && surface.dismissOnOutside
        windows: [surface]
        onCleared: surface.outsideDismissed()
    }
    visible: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "personal-surface"
    WlrLayershell.layer: WlrLayer.Overlay
}
