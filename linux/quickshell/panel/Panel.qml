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
    readonly property real sideRoom: Math.max(0, (width - island.width) / 2 - edge - gap - Settings.panel.notchRadius)
    readonly property color ground: Qt.alpha(colors.background, custom ? tokens.backgroundOpacity : Settings.panel.opacity)
    readonly property real capsuleRadius: custom ? Math.min(barHeight / 2, tokens.radius) : barHeight / 2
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
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: Math.min(Settings.panel.islandWidth, Math.max(1, panel.width * 0.42))
        height: panel.barHeight
        clock: panel.clock
    }

    Row {
        id: leftZone
        anchors.left: parent.left
        anchors.leftMargin: panel.edge
        anchors.verticalCenter: parent.verticalCenter
        spacing: panel.gap
        Rectangle {
            id: tray
            height: panel.barHeight
            width: trayRow.width + 8
            visible: trayRow.visibleCount > 0
            radius: panel.capsuleRadius
            color: panel.ground
            Row {
                id: trayRow
                anchors.centerIn: parent
                spacing: 3
                readonly property int visibleCount: Math.min(trayRepeater.count, Math.max(0, Math.floor((panel.sideRoom - workspaceStrip.width - panel.gap - 8) / 19)))
                Repeater {
                    id: trayRepeater
                    model: panel.testMode ? [] : SystemTray.items
                    Item {
                        required property var modelData
                        required property int index
                        visible: index < trayRow.visibleCount
                        width: 16
                        height: panel.barHeight
                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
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
            height: panel.barHeight
            width: Math.min(panel.sideRoom, panel.workspaceIds.length * 16 + 8)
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
                        width: Math.max(0, (workspaceStrip.width - 8) / Math.max(1, panel.workspaceIds.length))
                        height: panel.barHeight
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(slot.width, Settings.panel.workspaceDot * (slot.active ? 2 : 1))
                            height: Math.min(width, Settings.panel.workspaceDot)
                            radius: Math.min(width, height) / 2
                            color: slot.active ? panel.colors.text : slot.occupied ? panel.colors.textMuted : Qt.alpha(panel.colors.textMuted, 0.48)
                        }
                        MouseArea {
                            anchors.fill: parent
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
        anchors.right: parent.right
        anchors.rightMargin: panel.edge
        anchors.verticalCenter: parent.verticalCenter
        height: panel.barHeight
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
