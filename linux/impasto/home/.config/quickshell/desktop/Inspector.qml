// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   I   N   S   P   E   C   T   O   R                                      │
// │   widget inspector · per-widget appearance                               │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import Quickshell.Widgets

import "../theme"
import "../services"
import "../components"

// Per-widget settings on a card beside the widget: shape, style, ink, opacity
// and removal. The first tile of each row follows the desktop default.
//
// Fills the surface so the card can go to the right of, the left of or below
// the widget, and so clicks on the card do not reach the background.
Item {
    id: root

    required property Item board

    readonly property string key: DesktopService.selected
    readonly property var row: DesktopService.entryOf(root.key)
    readonly property string moduleId: root.row ? root.row.id : ""
    readonly property var entry: ModuleService.entry(root.moduleId)
    readonly property var box: DesktopService.geometry(
        root.row ?? ({}), root.board.width, root.board.height)

    // A deck of notes on an edge rather than a widget on a cell: no shape, and
    // a list of notes.
    readonly property bool deck: DesktopService.isDeck(root.row)
    readonly property bool onNote: root.moduleId === "notes"

    readonly property int cardWidth: 312
    readonly property int pad: 14
    readonly property int gap: 14

    Rectangle {
        id: card

        // To the right of the widget, else the left, else below; kept on the
        // board.
        readonly property bool rightFits:
            root.box.x + root.box.width + root.gap + card.width
                <= root.board.width - Theme.desktopGutter
        readonly property bool leftFits:
            root.box.x - root.gap - card.width >= Theme.desktopGutter

        // Anything on the bottom edge has no side: the card goes above.
        readonly property bool above: (root.deck) && root.row.edge === "bottom"

        x: card.above ? Math.max(Theme.desktopGutter, root.box.x + Theme.desktopGutter)
            : card.rightFits ? root.box.x + root.box.width + root.gap
            : (card.leftFits ? root.box.x - root.gap - card.width
                : Math.max(Theme.desktopGutter, Math.min(
                    root.board.width - Theme.desktopGutter - card.width, root.box.x)))
        y: card.above ? root.box.y - root.gap - card.height
            : Math.max(Theme.desktopGutter, Math.min(
                root.board.height - Theme.desktopGutter - card.height,
                card.rightFits || card.leftFits
                    ? root.box.y : root.box.y + root.box.height + root.gap))

        width: root.cardWidth
        height: column.implicitHeight + 2 * root.pad
        radius: Theme.radiusLarge
        color: Theme.island
        border.color: Theme.borderIn(QsWindow.window)
        border.width: 1

        Behavior on x { NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing } }
        Behavior on y { NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing } }

        // Exclusive from the press; otherwise the background's tap handler also
        // fires and closes the card.
        TapHandler {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            gesturePolicy: TapHandler.ReleaseWithinBounds
        }

        Column {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.pad
            spacing: 12

            // ── TITLE AND REMOVE ────────────────────────────────────────────

            Item {
                width: parent.width
                height: 28

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.entry
                        ? (root.deck ? `${Tr.t(root.entry.name)} · ${Tr.t("Notes on the edge")}` : Tr.t(root.entry.name))
                        : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.DemiBold
                    color: Theme.text
                }

                PillButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.t("Remove")
                    implicitHeight: 26
                    onClicked: DesktopService.remove(root.key)
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.hairline }

            // ── SHAPE ───────────────────────────────────────────────────────
            //
            // The families this module has a face for, as footprints in cells.
            // The same choice as dragging the corner handle.

            Text {
                visible: !root.deck
                text: Tr.t("Shape")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }

            Row {
                visible: !root.deck
                spacing: 8

                Repeater {
                    model: root.deck ? []
                        : DesktopService.familiesFor(root.moduleId, DesktopService.themeOf(root.row))

                    Rectangle {
                        id: shapeTile

                        required property string modelData

                        readonly property var shape: DesktopService.family(shapeTile.modelData)
                        readonly property bool current:
                            DesktopService.familyOf(root.row) === shapeTile.modelData

                        width: shapeTile.shape.cols * 9 + 12
                        height: 48
                        radius: Theme.radiusSmall
                        color: shapeTile.current ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                        border.color: shapeTile.current ? Theme.accent : Theme.hairline
                        border.width: 1

                        Rectangle {
                            anchors.centerIn: parent
                            width: shapeTile.shape.cols * 9
                            height: shapeTile.shape.rows * 9
                            radius: 3
                            color: shapeTile.current ? Theme.accent : Theme.textMuted
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: DesktopService.setFamily(root.key, shapeTile.modelData)
                        }
                    }
                }
            }

            // ── WHERE ───────────────────────────────────────────────────────
            //
            // For a note: a grid cell or one of the three edges. Picking an
            // edge moves the note to that edge's deck; for a deck, it moves the
            // whole deck.

            Text {
                visible: root.onNote
                text: Tr.t("Where")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }

            Row {
                visible: root.onNote
                spacing: 8

                Repeater {
                    model: (root.onNote ? [
                        { id: "grid", label: Tr.t("Grid"), icon: "󰕰" }
                    ] : []).concat(root.onNote ? [
                        { id: "left", label: Tr.t("Left"), icon: "󰞕" },
                        { id: "right", label: Tr.t("Right"), icon: "󰞘" },
                        { id: "bottom", label: Tr.t("Bottom"), icon: "󰞖" }
                    ] : [])

                    Rectangle {
                        id: whereTile

                        required property var modelData

                        readonly property bool current: root.deck
                            ? root.row.edge === whereTile.modelData.id
                            : whereTile.modelData.id === "grid"


                        width: 64
                        height: 48
                        radius: Theme.radiusSmall
                        color: whereTile.current ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                        border.color: whereTile.current ? Theme.accent : Theme.hairline
                        border.width: 1

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: whereTile.modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                                color: whereTile.current ? Theme.accent : Theme.textMuted
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: whereTile.modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: whereTile.current ? Theme.text : Theme.textMuted
                            }
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: {
                                const where = whereTile.modelData.id
                                if (whereTile.current)
                                    return
                                const name = DesktopService.nameOf(root.row)
                                if (root.deck) {
                                    if (where === "grid")
                                        return
                                    DesktopService.setDeckEdge(root.key, name, where)
                                    return
                                }
                                DesktopService.noteToEdge(root.key, name, where)
                            }
                        }
                    }
                }
            }

            // ── ALIGNMENT ───────────────────────────────────────────────────
            //
            // For a deck: the start, centre or end of its edge. Finer placement
            // is the grip before the first tab.

            Text {
                visible: root.deck
                text: Tr.t("Along the edge")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }

            Row {
                visible: root.deck
                spacing: 8

                Repeater {
                    model: root.deck ? [
                        { value: 0, label: Tr.t("Start") },
                        { value: 0.5, label: Tr.t("Middle") },
                        { value: 1, label: Tr.t("End") }
                    ] : []

                    Rectangle {
                        id: alongTile

                        required property var modelData

                        readonly property bool current: root.deck
                            && Math.abs(DesktopService.alongOf(root.row) - alongTile.modelData.value) < 0.01

                        width: 64
                        height: 30
                        radius: Theme.radiusSmall
                        color: alongTile.current ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                        border.color: alongTile.current ? Theme.accent : Theme.hairline
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: alongTile.modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            color: alongTile.current ? Theme.text : Theme.textMuted
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: DesktopService.setDeckAlong(root.key, alongTile.modelData.value)
                        }
                    }
                }
            }

            // ── NOTES ───────────────────────────────────────────────────────
            //
            // For a deck: every note, ticked on or off this edge, in the order
            // ticked. Ticking a note here moves it from wherever it was.

            Item {
                visible: root.deck
                width: parent.width
                height: 28

                Heading {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.t("New notes land here")
                }

                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.deck && root.row.takesNew === true
                    onToggled: checked => DesktopService.setTakesNew(root.key, checked)
                }
            }

            Text {
                visible: root.deck
                text: Tr.t("Which notes")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }

            Column {
                visible: root.deck
                width: parent.width
                spacing: 4

                Repeater {
                    model: ScriptModel {
                        values: root.deck ? NotesService.live : []
                        objectProp: "key"
                    }

                    Rectangle {
                        id: tickRow

                        required property var modelData

                        readonly property bool on: root.deck
                            && DesktopService.deckNotes(root.row).indexOf(tickRow.modelData.key) >= 0
                        readonly property string elsewhere: {
                            const place = DesktopService.placementOf(tickRow.modelData.key)
                            return tickRow.on || place === "" ? "" : place
                        }

                        width: parent.width
                        height: 26
                        radius: Theme.radiusSmall
                        color: tickHover.hovered ? Theme.surfaceHoverIn(QsWindow.window) : Qt.alpha(Theme.surfaceHoverIn(QsWindow.window), 0)

                        Row {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14
                                height: 14
                                radius: 4
                                color: tickRow.on ? Theme.accent : "transparent"
                                border.color: tickRow.on ? Theme.accent : Theme.textMuted
                                border.width: 1.5

                                Text {
                                    anchors.centerIn: parent
                                    visible: tickRow.on
                                    text: "󰄬"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.accentText
                                }
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8
                                height: 8
                                radius: 4
                                color: NotesService.tintColor(tickRow.modelData.tint)
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 30 - (elsewhereMark.visible ? elsewhereMark.width + 8 : 0)
                                text: NotesService.titleOf(tickRow.modelData)
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: tickRow.on ? Theme.text : Theme.textMuted
                            }

                            Text {
                                id: elsewhereMark

                                anchors.verticalCenter: parent.verticalCenter
                                visible: tickRow.elsewhere !== ""
                                text: tickRow.elsewhere === "grid" ? "󰕰" : "󰞘"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }

                        HoverHandler { id: tickHover; cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: DesktopService.toggleDeckNote(root.key, tickRow.modelData.key)
                        }
                    }
                }
            }

            // ── NOTE ────────────────────────────────────────────────────────
            //
            // For a notes widget on a cell: the front of the deck (the default
            // when the row names none), then every note.

            Text {
                visible: root.onNote && !root.deck
                text: Tr.t("Which note")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.textMuted
            }

            Flow {
                visible: root.onNote && !root.deck
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.onNote && !root.deck
                        ? [{ key: "", text: Tr.t("The newest"), tint: "" }].concat(NotesService.live)
                        : []

                    Rectangle {
                        id: noteTile

                        required property var modelData

                        readonly property string noteKey: noteTile.modelData.key
                        readonly property bool current:
                            (root.row && root.row.note ? root.row.note : "") === noteTile.noteKey
                        readonly property string line: noteTile.noteKey === ""
                            ? noteTile.modelData.text
                            : NotesService.titleOf(noteTile.modelData)

                        width: Math.min(tileLine.implicitWidth + 24 + (noteTile.noteKey === "" ? 0 : 12), 140)
                        height: 26
                        radius: Theme.radiusPill
                        color: noteTile.current ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                        border.color: noteTile.current ? Theme.accent : Theme.hairline
                        border.width: 1

                        Row {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: noteTile.noteKey !== ""
                                width: 7
                                height: 7
                                radius: 3.5
                                color: NotesService.tintColor(noteTile.modelData.tint)
                            }

                            Text {
                                id: tileLine

                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, noteTile.width - 24 - (noteTile.noteKey === "" ? 0 : 12))
                                text: noteTile.line
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: noteTile.current ? Theme.text : Theme.textMuted
                            }
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: DesktopService.update(root.key, { note: noteTile.noteKey || null })
                        }
                    }
                }
            }

        }
    }

    // ── PIECES ──────────────────────────────────────────────────────────────

    component Heading: Text {
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeLabel
        font.weight: Font.DemiBold
        color: Theme.textMuted
    }

}
