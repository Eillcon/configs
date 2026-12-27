import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import "../core"
import "../island" as UI

PanelWindow {
    id: panel
    required property date clock
    required property bool testMode
    readonly property var profile: Settings.componentStyle("panel")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property bool custom: !!Settings.appearance.components.panel
    readonly property int barHeight: Settings.panel.height
    readonly property real edge: Settings.panel.sideMargin
    readonly property real gap: Settings.panel.spacing
    readonly property real layoutWidth: testMode && screen ? screen.width : width
    readonly property int sideHeight: barHeight - Settings.panel.sideTopInset
    readonly property real sideRoom: Math.max(0, (layoutWidth - island.width) / 2 - edge - gap)
    // Expose measured item geometry rather than a declaration of intended placement.
    readonly property var geometryStatus: ({
        width: layoutWidth, islandX: island.x, islandWidth: island.width,
        leftX: leftZone.x, leftWidth: leftZone.width, rightX: sound.x,
        rightWidth: sound.width, sideY: leftZone.y, sideHeight: workspaceStrip.height
    })
    readonly property color ground: Qt.alpha(colors.background, custom ? tokens.backgroundOpacity : Settings.panel.opacity)
    readonly property real capsuleRadius: custom ? Math.min(sideHeight / 2, tokens.radius) : sideHeight / 2
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property int activeWorkspace: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 0
    readonly property var workspaceIds: Object.keys(Settings.shortcuts.native).filter(k => /^workspace_[0-9]+$/.test(k)).map(k => Number(k.split("_")[1])).sort((a,b) => a-b)
    readonly property var audio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
    readonly property bool audioAvailable: audio !== null && Number.isFinite(audio.volume)

    anchors { top: true; left: true; right: true }
    implicitHeight: barHeight
    exclusiveZone: testMode ? 0 : barHeight
    visible: !testMode
    color: "transparent"
    WlrLayershell.namespace: "personal-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    // Absolute centring: left and right content may change independently.
    UI.Island {
        id: island
        x: (panel.layoutWidth - width) / 2
        y: 0
        width: Math.min(Settings.panel.islandWidth, Math.max(1, panel.layoutWidth * 0.42))
        height: panel.barHeight
        clock: panel.clock
    }

    Row {
        id: leftZone
        // Impasto Bar.qml grouped placement: against the island, not the screen edge.
        x: island.x - panel.gap - width
        y: Settings.panel.sideTopInset
        width: workspaceStrip.width + (trayRow.visibleCount > 0 ? tray.width + spacing : 0)
        height: panel.sideHeight
        spacing: panel.gap
        Rectangle {
            id: tray
            height: panel.sideHeight
            width: trayRow.visibleCount * trayRow.slot + 2 * Settings.panel.trayPadding
            visible: trayRow.visibleCount > 0
            radius: panel.capsuleRadius
            color: panel.ground
            Row {
                id: trayRow
                anchors.centerIn: parent
                spacing: 0
                readonly property int slot: Math.max(1, panel.barHeight - 6)
                readonly property int mark: Math.round(panel.barHeight * 0.44)
                readonly property int visibleCount: Math.min(trayRepeater.count, Math.max(0, Math.floor((panel.sideRoom - workspaceStrip.width - panel.gap - 2 * Settings.panel.trayPadding) / slot)))
                Repeater {
                    id: trayRepeater
                    model: panel.testMode ? [] : SystemTray.items
                    Item {
                        required property var modelData
                        required property int index
                        visible: index < trayRow.visibleCount
                        width: trayRow.slot
                        height: trayRow.slot
                        Image {
                            anchors.centerIn: parent
                            width: trayRow.mark
                            height: trayRow.mark
                            source: parent.visible ? modelData.icon : ""
                            fillMode: Image.PreserveAspectFit
                        }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: mouse => {
                                if ((mouse.button === Qt.RightButton || modelData.onlyMenu) && modelData.hasMenu) {
                                    const pt = mapToItem(panel.contentItem, 0, height)
                                    modelData.display(panel, Math.round(pt.x), Math.round(pt.y))
                                } else if (mouse.button === Qt.MiddleButton) modelData.secondaryActivate()
                                else if (mouse.button === Qt.LeftButton) modelData.activate()
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            id: workspaceStrip
            readonly property int count: panel.workspaceIds.length
            readonly property real naturalWidth: Math.max(0, count * Settings.panel.workspaceDot +
                (panel.workspaceIds.includes(panel.activeWorkspace) ? Settings.panel.workspaceActiveWidth - Settings.panel.workspaceDot : 0) +
                Math.max(0, count - 1) * Settings.panel.workspaceSpacing + Settings.panel.workspacePadding)
            readonly property real fit: Math.min(1, width / Math.max(1, naturalWidth))
            height: panel.sideHeight
            width: Math.min(panel.sideRoom, naturalWidth)
            visible: width > 0
            radius: panel.capsuleRadius
            color: panel.ground
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: panel.workspaceIds
                    Item {
                        id: slot
                        required property int modelData
                        readonly property bool active: panel.activeWorkspace === modelData
                        readonly property var workspace: Hyprland.workspaces.values.find(w => w.id === modelData)
                        readonly property bool occupied: !!workspace && workspace.toplevels.values.length > 0
                        readonly property real mark: active ? Settings.panel.workspaceActiveWidth : Settings.panel.workspaceDot
                        width: (mark + Settings.panel.workspaceSpacing) * workspaceStrip.fit
                        height: panel.sideHeight
                        Rectangle {
                            anchors.centerIn: parent
                            width: slot.mark * workspaceStrip.fit
                            height: Math.min(width, Settings.panel.workspaceDot * workspaceStrip.fit)
                            radius: Math.min(width, height) / 2
                            color: slot.active || slot.occupied || mouse.containsMouse ? panel.colors.accent
                                : panel.custom ? panel.colors.textMuted : "#4d4d4d"
                            opacity: slot.active || mouse.containsMouse ? 1 : slot.occupied ? 0.55 : 1
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (slot.workspace) slot.workspace.activate()
                                else Hyprland.dispatch("workspace " + slot.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: sound
        x: island.x + island.width + panel.gap
        y: Settings.panel.sideTopInset
        height: panel.sideHeight
        width: Math.min(panel.sideRoom, soundLabel.implicitWidth + 16)
        visible: panel.audioAvailable && width > 0
        color: panel.ground
        radius: panel.capsuleRadius
        Text {
            id: soundLabel
            anchors.centerIn: parent
            width: Math.max(0, Math.min(implicitWidth, sound.width - 8))
            elide: Text.ElideRight
            text: panel.audioAvailable ? (panel.audio.muted ? "Muted" : "Vol " + Math.round(panel.audio.volume * 100) + "%") : ""
            font.family: panel.tokens.fontFamily
            font.pixelSize: Settings.panel.dateFontPixels
            color: panel.colors.text
        }
        MouseArea {
            anchors.fill: parent
            onClicked: if (panel.audioAvailable) panel.audio.muted = !panel.audio.muted
        }
    }
}
