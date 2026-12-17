
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

import "../../theme"
import "../../services"

ColumnLayout {
    id: root

    signal closed()

    readonly property var windows:
        HyprlandService.clients.concat(HyprlandService.minimizedClients)

    readonly property int count: windows.length
    readonly property real gap: 12
    readonly property real horizontalPadding: 20
    readonly property real verticalPadding: 64

    readonly property var arrangement:
        calculateLayout(board.width, board.height)

    readonly property real previewScale: arrangement.scale

    function calculateLayout(w, h) {
        if (count === 0 || w <= 0 || h <= 0)
            return { scale: 0.001, positions: [] }

        let best = { scale: 0, positions: [] }

        for (let cols = 1; cols <= count; cols++) {
            let rows = []

            for (let i = 0; i < count; i += cols) {
                let items = windows.slice(i, i + cols)

                rows.push({
                    items: items,
                    width: items.reduce(
                        (sum, c) => sum + Math.max(1, c.size[0]), 0),
                    height: Math.max(
                        ...items.map(c => Math.max(1, c.size[1])))
                })
            }

            let scale = 1

            for (let row of rows) {
                scale = Math.min(scale,
                    (w - row.items.length * horizontalPadding
                        - (row.items.length - 1) * gap)
                    / row.width)
            }

            scale = Math.min(scale,
                (h - rows.length * verticalPadding
                    - (rows.length - 1) * gap)
                / rows.reduce((sum, row) => sum + row.height, 0))

            if (scale <= best.scale)
                continue

            let totalHeight = rows.reduce(
                (sum, row) => sum + row.height * scale
                    + verticalPadding, 0)
                + (rows.length - 1) * gap

            let y = (h - totalHeight) / 2
            let positions = []

            for (let row of rows) {
                let rowWidth = row.width * scale
                    + row.items.length * horizontalPadding
                    + (row.items.length - 1) * gap

                let x = (w - rowWidth) / 2
                let rowHeight = row.height * scale + verticalPadding

                for (let client of row.items) {
                    let tw = Math.max(1, client.size[0]) * scale
                        + horizontalPadding
                    let th = Math.max(1, client.size[1]) * scale
                        + verticalPadding

                    positions.push({
                        x: x,
                        y: y + (rowHeight - th) / 2,
                        width: tw,
                        height: th
                    })

                    x += tw + gap
                }

                y += rowHeight + gap
            }

            best = { scale: scale, positions: positions }
        }

        return best.scale > 0
            ? best
            : { scale: 0.001, positions: [] }
    }

    property int selected: 0
    spacing: 10

    function toplevelFor(client) {
        const entries = ToplevelManager.toplevels.values
        return entries.find(entry =>
            entry.appId === client.class &&
            entry.title === client.title)
            ?? entries.find(entry => entry.title === client.title)
            ?? null
    }

    function selectDirection(dx, dy) {
        const positions = arrangement.positions
        const current = positions[selected]

        if (!current)
            return

        const cx = current.x + current.width / 2
        const cy = current.y + current.height / 2

        let bestIndex = selected
        let bestScore = Infinity

        for (let i = 0; i < positions.length; i++) {
            if (i === selected)
                continue

            const p = positions[i]
            const x = p.x + p.width / 2 - cx
            const y = p.y + p.height / 2 - cy

            const forward = x * dx + y * dy
            const sideways = Math.abs(x * dy - y * dx)

            if (forward <= 0)
                continue

            const score = forward + sideways * 2

            if (score < bestScore) {
                bestScore = score
                bestIndex = i
            }
        }

        selected = bestIndex
    }

    onCountChanged: {
        selected = Math.max(0, Math.min(selected, count - 1))
    }

    function closeSelected() {
        const client = windows[selected]

        if (client)
            HyprlandService.closeWindow(client.address)
    }

    function activate() {
        const client = windows[selected]
        if (!client) {
            closed()
            return
        }

        if (client.workspace.name === HyprlandService.minimizedWorkspace)
            HyprlandService.restoreWindow(client.address)
        else
            HyprlandService.focusWindow(client.address)

        closed()
    }

    Keys.onLeftPressed: selectDirection(-1, 0)
    Keys.onRightPressed: selectDirection(1, 0)
    Keys.onUpPressed: selectDirection(0, -1)
    Keys.onDownPressed: selectDirection(0, 1)
    Keys.onReturnPressed: activate()
    Keys.onEnterPressed: activate()
    Keys.onEscapePressed: closed()

    Component.onCompleted: {
        HyprlandService.loadClients()
        forceActiveFocus()
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: root.count === 0 ? "No open windows"
            : root.count + (root.count === 1 ? " window" : " windows")
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
    }

    Item {
        id: board
        Layout.fillWidth: true
        Layout.fillHeight: true

        Item {
            anchors.fill: parent

            Repeater {
                model: root.windows

                Rectangle {
                    id: tile

                    required property var modelData
                    required property int index

                    readonly property var placement:
                        root.arrangement.positions[index]
                        ?? { x: 0, y: 0, width: 1, height: 1 }

                    x: placement.x
                    y: placement.y
                    width: placement.width
                    height: placement.height
                    visible: index < root.arrangement.positions.length

                    radius: Theme.radiusLarge
                    color: Theme.island
                    border.width: root.selected === index ? 2 : 1
                    border.color: root.selected === index
                        ? Theme.accent : Theme.islandBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Item {
                            id: preview

                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ScreencopyView {
                                id: capture

                                anchors.centerIn: parent

                                width: Math.max(1,
                                    tile.modelData.size[0] * root.previewScale)

                                height: Math.max(1,
                                    tile.modelData.size[1] * root.previewScale)

                                captureSource: root.toplevelFor(tile.modelData)
                                live: true
                                paintCursor: false

                                constraintSize: Qt.size(
                                    Math.max(1, Math.round(width)),
                                    Math.max(1, Math.round(height)))
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 48
                                height: 48
                                visible: !capture.hasContent
                                source: Theme.appIcon(tile.modelData.class)
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: tile.modelData.title || tile.modelData.class
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: tile.modelData.workspace.name
                                === HyprlandService.minimizedWorkspace
                                ? "Minimized"
                                : "Workspace " + tile.modelData.workspace.id
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onEntered: root.selected = tile.index

                        onClicked: {
                            root.selected = tile.index
                            root.activate()
                        }
                    }
                }
            }
        }
    }
}
