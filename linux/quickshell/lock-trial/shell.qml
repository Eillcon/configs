import QtQuick
import "island" as UI
import "components" as Shared
import "core"
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import Quickshell.Io

ShellRoot {
    id: root
    property var appearance: ({ colors: { background: "#171714", text: "#ffffff", textMuted: "#cccccc", surface: "#303030", red: "#ff6666" }, style: { fontFamily: "sans-serif", fontMono: "monospace" }, panel: { islandWidth: 150, height: 20, opacity: 1 }, wallpaper: "" })
    FileView {
        path: Quickshell.env("HOME") + "/.config/personal-desktop/appearance/active.json"
        onLoaded: {
            try { root.appearance = JSON.parse(text()) }
            catch (error) { console.warn("Lock appearance:", error) }
        }
    }
    Component.onCompleted: Quickshell.watchFiles = false
    readonly property double requestedAt: Date.now()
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
                root.requested = false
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
            property bool mediaOpen: false
            Rectangle {
                anchors.fill: parent
                color: root.appearance.colors.background
                Rectangle {
                    id: wallpaperBackdrop
                    anchors.fill: parent
                    color: root.appearance.colors.background
                    Image {
                        anchors.fill: parent
                        source: root.appearance.wallpaper ? "file://" + Quickshell.env("HOME") + "/" + root.appearance.wallpaper : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Rectangle { anchors.fill: parent; color: "#44000000" }
                }
                MouseArea { anchors.fill: parent; enabled: surface.mediaOpen; onClicked: { surface.mediaOpen = false; field.forceActiveFocus() } }
                UI.Island {
                    id: island
                    z: 10
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    readonly property real expandedWidth: Math.min(Math.max(Settings.panel.islandWidth, 400), Math.max(1, parent.width * 0.42))
                    width: expanded ? expandedWidth : mediaCompact ? Math.min(expandedWidth, Math.max(Settings.panel.islandWidth, expandedWidth * 0.85)) : Math.min(Settings.panel.islandWidth, Math.max(1, parent.width * 0.42))
                    height: mediaOpen ? Math.max(Settings.panel.height, 180) : Settings.panel.height
                    clock: lockClock.date
                    lockedMode: true
                    expanded: mediaOpen
                    mediaOpen: surface.mediaOpen && mediaAvailable
                    onMediaAvailableChanged: if (!mediaAvailable) surface.mediaOpen = false
                    onToggleMedia: surface.mediaOpen = !surface.mediaOpen
                    Behavior on width { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
                    Behavior on height { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
                }
                SystemClock { id: lockClock; precision: SystemClock.Minutes }
                Column {
                    id: loginColumn
                    anchors.centerIn: parent
                    z: 1
                    spacing: 16
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(lockClock.date, "hh:mm")
                        font.family: root.appearance.style.fontFamily
                        font.pixelSize: 112
                        font.weight: Font.DemiBold
                        color: root.appearance.colors.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(lockClock.date, "dddd, d MMMM")
                        font.pixelSize: 26
                        color: root.appearance.colors.text
                    }
                    Item {
                        id: passwordBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320; height: 54
                        Shared.PasswordBackdrop {
                            anchors.fill: parent
                            backdrop: wallpaperBackdrop
                            backdropX: loginColumn.x + passwordBox.x
                            backdropY: loginColumn.y + passwordBox.y
                            tint: Qt.alpha(island.colors.background, island.opacityValue)
                            blurEnabled: island.tokens.blurEnabled && Settings.componentStyle("panel").style.blurEnabled
                                         && Settings.componentStyle("hyprland").style.blurEnabled
                            blurSize: Settings.componentStyle("hyprland").style.blurSize
                            blurPasses: Settings.componentStyle("hyprland").style.blurPasses
                            shown: field.text.length > 0 || root.busy
                        }
                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.margins: 12
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: root.appearance.colors.text
                            font.family: root.appearance.style.fontFamily
                            font.pixelSize: 22
                            font.letterSpacing: 5
                            echoMode: TextInput.Password
                            passwordMaskDelay: 0
                            cursorVisible: activeFocus && text.length > 0
                            focus: true
                            Keys.priority: Keys.BeforeItem
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Space && island.mediaOpen) {
                                    event.accepted = true
                                    if (!event.isAutoRepeat && island.player?.canTogglePlaying) island.player.togglePlaying()
                                    return
                                }
                                if (event.isAutoRepeat) return
                                const superKey = event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R
                                const altKey = event.key === Qt.Key_Alt
                                if ((superKey && (event.modifiers & Qt.AltModifier)) || (altKey && (event.modifiers & Qt.MetaModifier))) {
                                    if (island.mediaAvailable) surface.mediaOpen = !surface.mediaOpen
                                    event.accepted = true
                                }
                            }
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
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.message; color: root.appearance.colors.red; visible: text !== "" }

                }
            }
        }
        onSecureStateChanged: {
            if (secure) {
                console.info("Session lock secured in " + Math.round(Date.now() - root.requestedAt) + " ms")
                if (!pam.active) pam.start()
            }
        }
    }
}
