// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   T A S K S   B L O C K                                                  │
// │   tasks block · the next open tasks                                      │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../../theme"
import "../../../services"
import "../../../components"

// A compact task summary. Task records remain available to the calendar and
// command interface; this block does not launch a Kanban board.
Card {
    id: root

    property int cols: 2
    property int rows: 2

    signal panelRequested(string panel)

    readonly property bool square: root.cols === 1
    readonly property int pending: TasksService.pending
    readonly property int late: TasksService.overdue.length

    // Two grid rows hold the header and two tasks; each further row holds two
    // more.
    readonly property int capacity: Math.max(0, root.rows * 2 - 2)

    // ── SQUARE ──────────────────────────────────────────────────────────────

    Item {
        anchors.fill: parent
        visible: root.square

        Text {
            anchors.left: parent.left
            anchors.top: parent.top
            text: "󰄲"
            font.family: Theme.fontMono
            font.pixelSize: 20
            color: root.late > 0 ? Theme.red : Theme.accent
        }

        Text {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 3
            text: Tr.t("Tasks")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.DemiBold
            color: Theme.textMuted
        }

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 0

            Text {
                text: `${root.pending}`
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeWidget
                font.weight: Font.DemiBold
                color: Theme.text
            }

            Text {
                width: parent.width
                text: root.pending === 0
                    ? (TasksService.count === 0 ? Tr.t("nothing yet") : Tr.t("all done"))
                    : TasksService.summary
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                color: root.late > 0 ? Theme.red : Theme.textMuted
            }
        }

    }

    // ── LIST ────────────────────────────────────────────────────────────────

    ColumnLayout {
        anchors.fill: parent
        visible: !root.square
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 10
                color: root.late > 0
                    ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2)
                    : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)

                Text {
                    anchors.centerIn: parent
                    text: "󰄲"
                    font.family: Theme.fontMono
                    font.pixelSize: 17
                    color: root.late > 0 ? Theme.red : Theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: Tr.t("Tasks")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.DemiBold
                    color: Theme.text
                }

                Text {
                    Layout.fillWidth: true
                    text: root.pending === 0
                        ? (TasksService.count === 0 ? Tr.t("Nothing on the board") : Tr.t("All done"))
                        : Tr.t("%1 to do · %2").arg(root.pending).arg(TasksService.summary)
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: root.late > 0 ? Theme.red : Theme.textMuted
                }
            }

        }

        Repeater {
            model: ScriptModel {
                values: TasksService.queue.slice(0, root.capacity)
                objectProp: "key"
            }

            TaskRow {
                required property var modelData

                Layout.fillWidth: true
                task: modelData
            }
        }

        Item { Layout.fillHeight: true }
    }
}
