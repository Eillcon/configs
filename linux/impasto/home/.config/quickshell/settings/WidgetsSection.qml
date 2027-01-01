// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   W I D G E T S   S E C T I O N                                          │
// │   desktop · arranging, the widgets' look, and when they leave            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../theme"
import "../services"
import "../components"

// The desktop under the windows: the way into arranging it, the look every
// widget follows unless it has its own, and what leaves when a window opens.
// Widgets are placed, resized and styled on the desktop itself; this page
// only enters that mode.
SettingsSection {
    id: root

    // Unused: this page has no parts, but `SettingsPanel` sets it on all pages.
    property string tab: ""

    // `SettingsPanel` closes the window on this.
    signal arranging()

    SettingGroup {
        title: Tr.t("Sticky notes")
        note: Tr.t("Arrange sticky notes on the wallpaper or screen edges.")

        SettingRow {
            label: Tr.t("Arrange notes")
            reading: DesktopService.widgets.length > 0
                ? `${DesktopService.widgets.length} ${Tr.t("on the wallpaper")}`
                : Tr.t("Nothing on the wallpaper yet")

            PillButton {
                text: Tr.t("Edit")
                implicitHeight: 30
                onClicked: {
                    // The card opens on the screen this window is on.
                    DesktopService.edit(true, root.QsWindow.window?.screen?.name
                        || MonitorService.effectivePrimaryName)
                    root.arranging()
                }
            }
        }
    }

    SettingGroup {
        title: Tr.t("Look")
        SettingRow {
            label: Tr.t("Shadow")
            reading: SettingsService.widgetShadow
                ? Tr.t("Lifted off the wallpaper") : Tr.t("Flat")

            ToggleSwitch {
                checked: SettingsService.widgetShadow
                onToggled: checked => SettingsService.set("widgetShadow", checked)
            }
        }
    }

    SettingGroup {
        title: Tr.t("Behaviour")
        note: Tr.t("What makes way when a window opens on the workspace.")

        SettingRow {
            label: Tr.t("Notes on the edges")
            reading: SettingsService.deckOnEmpty
                ? Tr.t("Gone while a window is open") : Tr.t("Over the windows")

            ToggleSwitch {
                checked: SettingsService.deckOnEmpty
                onToggled: checked => SettingsService.set("deckOnEmpty", checked)
            }
        }

    }
}
