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
    // Standalone process, independent of the desktop shell's restart lifecycle.
    // A direct launch remains a cold lock; the session helper preloads it idle.
    readonly property bool persistent: Quickshell.env("CONFIGS_LOCK_PRELOAD") === "1"
    readonly property string displayName: Quickshell.env("WAYLAND_DISPLAY")
    property bool requested: !persistent
    property bool retiring: false
    property int requestSerial: persistent ? 0 : 1
    property int securedSerial: 0
    property double requestedAt: Date.now()
    property bool busy: false
    property string message: ""
    readonly property var appearance: Settings.appearance
    readonly property string wallpaperUrl: appearance.wallpaper ? "file://" + Quickshell.env("HOME") + "/" + appearance.wallpaper : ""

    // Code is never reloaded while a secure lock may be active. Refresh only
    // committed appearance data; the session helper retires idle stale code.
    Component.onCompleted: Quickshell.watchFiles = false
    FileView {
        id: appearanceFile
        path: Quickshell.env("HOME") + "/.config/personal-desktop/appearance/active.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text())
                if (data.style && data.colors && data.panel) Settings.committedAppearance = data
            } catch (error) { console.warn("Lock appearance:", error) }
        }
    }
    // Quickshell keeps the wallpaper decoded in its image cache before locking.
    Image {
        source: root.wallpaperUrl
        asynchronous: true
        cache: true
        visible: false
    }
    IpcHandler {
        target: "locker"
        function request(display: string): int {
            if (display !== root.displayName || root.retiring) return -1
            if (!root.requested && !lock.secure) {
                root.requestSerial += 1
                root.requestedAt = Date.now()
                root.message = ""
                root.busy = false
                root.requested = true
            }
            return root.requestSerial
        }
        function secured(display: string): int {
            return display === root.displayName ? root.securedSerial : -1
        }
        function revision(display: string): string {
            return display === root.displayName ? Settings.codeRevision : ""
        }
        // No unlock method. Retire an idle daemon only, never an active or
        // pending session lock. Reject requests once retirement begins.
        function retireIdle(display: string): bool {
            if (display !== root.displayName || root.requested || lock.secure || pam.active || root.retiring) return false
            root.retiring = true
            Qt.callLater(() => Qt.quit())
            return true
        }
    }
    readonly property var players: Mpris.players.values.filter(p => (p.trackTitle ?? "").trim().length > 0 && p.canControl)
    readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
    PamContext {
        id: pam
        config: "login"
        onCompleted: result => {
            root.busy = false
            if (result === PamResult.Success) {
                root.requested = false
                if (!root.persistent) Qt.quit()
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
                        source: root.wallpaperUrl
                        asynchronous: true
                        cache: true
                        fillMode: Image.PreserveAspectCrop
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
            if (!secure) return
            root.securedSerial = root.requestSerial
            console.info("Session lock secured in " + (Date.now() - root.requestedAt) + " ms")
            if (!pam.active) pam.start()
        }
    }
}
