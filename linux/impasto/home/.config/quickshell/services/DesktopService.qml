// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   D   E   S   K   T   O   P       S   E   R   V   I   C   E              │
// │   wallpaper context menu and path utilities                               │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQml
import Quickshell
import "../theme"

// The desktop menu coordinates are shared across monitors. Saved widget
// layouts remain in SettingsService as inert data; no renderer reads them.
Singleton {
    id: root

    readonly property var insets: ({
        top: Theme.barReserve,
        left: DockService.edge === "left" ? DockService.zone : 0,
        right: DockService.edge === "right" ? DockService.zone : 0,
        bottom: DockService.edge === "bottom" ? DockService.zone : 0
    })

    property var menu: null

    function openMenu(name: string, x: real, y: real): void {
        root.menu = { screen: name, x: x, y: y }
    }

    function closeMenu(): void {
        root.menu = null
    }

    signal settingsRequested()

    function urlOf(path: string): string {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }
}
