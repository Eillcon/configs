import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import "../core"
import "../components" as UI

ShellRoot {
    id: root
    property bool requested: true
    property bool busy: false
    property string message: ""
    readonly property var players: Mpris.players.values.filter(p => (p.trackTitle ?? "").trim().length > 0 && p.canControl)
    readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
    PamContext {
        id: pam
        config: "login"
        onCompleted: result => {
            root.busy = false
            if (result === PamResult.Success) {
                lock.locked = false
                Qt.quit()
            } else {
                root.message = "Authentication failed"
            }
        }
        onError: error => {
            root.busy = false
            root.message = "Authentication unavailable"
        }
    }
    WlSessionLock {
        id: lock
        locked: root.requested
        WlSessionLockSurface {
            id: surface
            Rectangle {
                anchors.fill: parent
                color: Settings.appearance.colors.background
                Image {
                    anchors.fill: parent
                    source: Qt.resolvedUrl("file://" + Quickshell.env("HOME") + "/" + Settings.appearance.wallpaper)
                    fillMode: Image.PreserveAspectCrop
                }
                Rectangle { anchors.fill: parent; color: "#44000000" }
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(100, Settings.panel.islandWidth || 150)
                    height: Math.max(20, Settings.panel.height || 20)
                    color: "transparent"
                    UI.IslandBackground {
                        anchors.fill: parent
                        fill: Qt.alpha(Settings.componentStyle("island").colors.background, Settings.panel.opacity ?? 1)
                        corner: parent.height / 2
                        notchRadius: Settings.panel.notchRadius || 8
                        outlineWidth: 0
                        outlineColor: "transparent"
                    }
                    Text { anchors.centerIn: parent; text: "󰌾"; color: Settings.appearance.colors.text; font.family: Settings.appearance.style.fontMono; font.pixelSize: 16 }
                }
                SystemClock { id: clock; precision: SystemClock.Minutes }
                Column {
                    anchors.centerIn: parent
                    spacing: 16
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(clock.date, "hh:mm")
                        font.family: Settings.appearance.style.fontFamily
                        font.pixelSize: 112
                        font.weight: Font.DemiBold
                        color: Settings.appearance.colors.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(clock.date, "dddd, d MMMM")
                        font.pixelSize: 26
                        color: Settings.appearance.colors.text
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320; height: 54; radius: 27
                        color: Settings.appearance.colors.surface
                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.margins: 12
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: Settings.appearance.colors.text
                            font.pixelSize: 22
                            echoMode: TextInput.Password
                            passwordMaskDelay: 0
                            focus: true
                            enabled: !root.busy
                            onAccepted: {
                                if (!pam.responseRequired) {
                                    if (!pam.active) pam.start()
                                    root.message = "Press Enter again"
                                    return
                                }
                                root.busy = true
                                root.message = ""
                                pam.respond(text)
                                clear()
                            }
                            Component.onCompleted: forceActiveFocus()
                        }
                        Text { anchors.centerIn: parent; visible: field.text.length === 0; text: "Password"; color: Settings.appearance.colors.textMuted }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.message; color: Settings.appearance.colors.red; visible: text !== "" }
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.player !== null
                        spacing: 8
                        Image { anchors.horizontalCenter: parent.horizontalCenter; width: 100; height: 100; source: root.player?.trackArtUrl || ""; fillMode: Image.PreserveAspectFit; visible: status === Image.Ready }
                        Text { width: 400; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.player?.trackTitle || ""; color: Settings.appearance.colors.text; font.pixelSize: 22 }
                        Text { width: 400; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.player?.trackArtist || ""; color: Settings.appearance.colors.textMuted; font.pixelSize: 16 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 24
                            Repeater {
                                model: ["󰒮", root.player?.isPlaying ? "󰏤" : "󰐊", "󰒭"]
                                Text {
                                    required property int index
                                    required property string modelData
                                    text: modelData
                                    font.family: Settings.appearance.style.fontMono
                                    font.pixelSize: 30
                                    color: Settings.appearance.colors.text
                                    opacity: control.enabled ? 1 : 0.3
                                    MouseArea { id: control; anchors.fill: parent; enabled: index === 0 ? (root.player?.canGoPrevious ?? false) : index === 1 ? (root.player?.canTogglePlaying ?? false) : (root.player?.canGoNext ?? false); cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: { if (!root.player) return; if (index === 0) root.player.previous(); else if (index === 1) root.player.togglePlaying(); else root.player.next() } }
                                }
                            }
                        }
                    }
                }
            }
        }
        onSecureStateChanged: if (secure && !pam.active) pam.start()
    }
}
