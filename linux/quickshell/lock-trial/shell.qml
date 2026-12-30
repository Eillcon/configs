import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import "../core" as Core

ShellRoot {
    id: root
    property bool requested: true
    property bool busy: false
    property string message: ""
    property var player: Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0] || null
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
                color: Core.Settings.appearance.colors.background
                Image {
                    anchors.fill: parent
                    source: "file://" + Quickshell.env("HOME") + "/" + Core.Settings.appearance.wallpaper
                    fillMode: Image.PreserveAspectCrop
                }
                Rectangle { anchors.fill: parent; color: "#44000000" }
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Core.Settings.panel.islandWidth
                    height: Core.Settings.panel.height + 8
                    radius: 12
                    color: Core.Settings.appearance.colors.background
                    Text { anchors.centerIn: parent; text: "󰌾"; color: Core.Settings.appearance.colors.text; font.family: Core.Settings.appearance.style.fontMono; font.pixelSize: 16 }
                }
                SystemClock { id: clock; precision: SystemClock.Minutes }
                Column {
                    anchors.centerIn: parent
                    spacing: 16
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(clock.date, "hh:mm")
                        font.family: Core.Settings.appearance.style.fontFamily
                        font.pixelSize: 112
                        font.weight: Font.DemiBold
                        color: Core.Settings.appearance.colors.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(clock.date, "dddd, d MMMM")
                        font.pixelSize: 26
                        color: Core.Settings.appearance.colors.text
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320; height: 54; radius: 27
                        color: Core.Settings.appearance.colors.surface
                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.margins: 12
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: Core.Settings.appearance.colors.text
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
                        Text { anchors.centerIn: parent; visible: field.text.length === 0; text: "Password"; color: Core.Settings.appearance.colors.textMuted }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.message; color: Core.Settings.appearance.colors.red; visible: text !== "" }
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.player !== null
                        spacing: 8
                        Image { anchors.horizontalCenter: parent.horizontalCenter; width: 100; height: 100; source: root.player?.trackArtUrl || ""; fillMode: Image.PreserveAspectFit; visible: status === Image.Ready }
                        Text { width: 400; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.player?.trackTitle || ""; color: Core.Settings.appearance.colors.text; font.pixelSize: 22 }
                        Text { width: 400; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.player?.trackArtist || ""; color: Core.Settings.appearance.colors.textMuted; font.pixelSize: 16 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 24
                            Repeater {
                                model: ["󰒮", root.player?.isPlaying ? "󰏤" : "󰐊", "󰒭"]
                                Text {
                                    required property int index
                                    required property string modelData
                                    text: modelData
                                    font.family: Core.Settings.appearance.style.fontMono
                                    font.pixelSize: 30
                                    color: Core.Settings.appearance.colors.text
                                    MouseArea { anchors.fill: parent; onClicked: { if (!root.player) return; if (index === 0) root.player.previous(); else if (index === 1) root.player.togglePlaying(); else root.player.next() } }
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
