// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   D   E   S   K   T   O   P                                              │
// │   wallpaper context menu under the windows                 │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

// A transparent bottom layer receives background clicks without raising
// anything over application windows. Only the menu uses the top layer.
PanelWindow {
    id: root
    CornerGuard {}

    readonly property string screenName: root.screen?.name ?? ""
    readonly property var menu: DesktopService.menu

    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.namespace: "impasto-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"

    mask: Region { width: root.width; height: root.height }

    Item {
        id: surface
        anchors.fill: parent
        anchors.topMargin: DesktopService.insets.top
        anchors.leftMargin: DesktopService.insets.left
        anchors.rightMargin: DesktopService.insets.right
        anchors.bottomMargin: DesktopService.insets.bottom

        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: eventPoint => {
                const point = surface.mapFromItem(null,
                    eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                DesktopService.openMenu(root.screenName, point.x, point.y)
            }
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: DesktopService.closeMenu()
        }
    }

    LazyLoader {
        active: root.menu !== null && root.menu.screen === root.screenName

        PanelWindow {
            id: menuWindow
            CornerGuard {}
            readonly property var menu: root.menu
            screen: root.screen
            anchors { top: true; left: true; right: true; bottom: true }
            WlrLayershell.namespace: "impasto-desktop-menu"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"

            mask: Region { width: menuWindow.width; height: menuWindow.height }

            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTapped: DesktopService.closeMenu()
            }

            PopMenu {
                x: DesktopService.insets.left + (menuWindow.menu
                    ? Math.max(Theme.desktopGutter, Math.min(
                        surface.width - Theme.desktopGutter - width, menuWindow.menu.x))
                    : 0)
                y: DesktopService.insets.top + (menuWindow.menu
                    ? Math.max(Theme.desktopGutter, Math.min(
                        surface.height - Theme.desktopGutter - height, menuWindow.menu.y))
                    : 0)
                rows: [
                    { id: "wallpaper", label: Tr.t("Wallpaper"), icon: "󰸉", warn: false },
                    { id: "palette", label: Tr.t("Palette"), icon: "󰏘", warn: false },
                    { id: "settings", label: Tr.t("Settings"), icon: "󰒓", warn: false }
                ]
                onChosen: id => {
                    DesktopService.closeMenu()
                    switch (id) {
                    case "wallpaper":
                        ModuleService.requestPanel("appearance")
                        break
                    case "palette":
                        ModuleService.requestPanel("palette")
                        break
                    case "settings":
                        DesktopService.settingsRequested()
                        break
                    }
                }
            }
        }
    }
}
