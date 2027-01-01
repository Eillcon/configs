// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   T A S K S   M O D U L E                                                │
// │   tasks · open count and the next few                                    │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../theme"
import "../../services"
import "../../components"

// A compact summary of upcoming tasks. The tick can still mark a task
// complete; task records remain stored independently of the removed board.
Item {
    id: root

    implicitWidth: holder.implicitWidth
    implicitHeight: holder.implicitHeight

    readonly property int pending: TasksService.pending
    readonly property int late: TasksService.overdue.length

    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: detail
    }

    Component {
        id: detail

        ModuleCard {
            title: Tr.t("Tasks")
            subtitle: root.pending === 0
                ? (TasksService.count === 0 ? Tr.t("Nothing on the board") : Tr.t("All done"))
                : TasksService.summary
            // The count to do, in red while any is late.
            figure: root.pending > 0 ? `${root.pending}` : ""
            figureColor: root.late > 0 ? Theme.red : Theme.text

            mark: RingIndicator {
                anchors.fill: parent
                thickness: 3
                progress: 0
                trackColor: Theme.indicatorDim

                Text {
                    anchors.centerIn: parent
                    text: "󰄲"
                    font.family: Theme.fontMono
                    font.pixelSize: 20
                    color: root.late > 0 ? Theme.red : Theme.indicator
                }
            }

            // Soonest first. The tick completes a task in place; the rest of
            // the row opens it.
            Repeater {
                model: ScriptModel {
                    values: TasksService.queue.slice(0, 3)
                    objectProp: "key"
                }

                TaskRow {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.cardRow
                    task: modelData
                }
            }

        }
    }
}
