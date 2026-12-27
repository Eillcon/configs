import Quickshell
import Quickshell.Wayland

PanelWindow {
    visible: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "personal-surface"
    WlrLayershell.layer: WlrLayer.Overlay
}
