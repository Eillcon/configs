// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   F   A   C   E                                                          │
// │   picks a widget face by module, family and theme                        │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import "../services"
import "./faces"
// The only remaining desktop face is the sticky note, retained independently.
Item {
    id: root
    property string moduleId: ""
    property string family: "4x2"
    property string theme: DesktopService.themeOf(null)
    property var ink: DesktopService.inkFor(null)
    property var row: null

    Loader {
        anchors.fill: parent
        active: root.moduleId === "notes"
        sourceComponent: NoteFace {
            family: root.family
            ink: root.ink
            row: root.row
        }
    }
}
