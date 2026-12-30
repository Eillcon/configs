import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import Quickshell.Io

ShellRoot {
    id: root
    component LockIslandBackground: Item {
        id: root
        required property color fill
        required property real corner
        required property real notchRadius
        property real outlineWidth: 0
        property color outlineColor: "transparent"
        readonly property real filletSize: Math.max(0,Math.min(notchRadius,corner,height/2))
        Rectangle {
            anchors.fill: parent
            radius: Math.min(root.corner,root.height/2)
            topLeftRadius: 0
            topRightRadius: 0
            color: root.fill
            border.width: Math.min(root.height/2,root.outlineWidth)
            border.color: root.outlineColor
        }
        Repeater {
            model: [false,true]
            Shape {
                id: fillet
                required property bool modelData
                visible: root.filletSize>0
                width: root.filletSize
                height: width
                x: modelData ? root.width : -width
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: root.fill
                    startX: fillet.modelData ? 0 : fillet.width
                    startY: 0
                    PathLine { x: fillet.modelData ? fillet.width : 0; y: 0 }
                    PathArc { radiusX:fillet.width; radiusY:fillet.height; direction:fillet.modelData ? PathArc.Counterclockwise : PathArc.Clockwise; x:fillet.modelData ? 0 : fillet.width; y:fillet.height }
                    PathLine { x:fillet.modelData ? 0 : fillet.width; y:0 }
                }
            }
        }
    }
    
    property var appearance: ({ colors: { background: "#171714", text: "#ffffff", textMuted: "#cccccc", surface: "#303030", red: "#ff6666" }, style: { fontFamily: "sans-serif", fontMono: "monospace" }, panel: { islandWidth: 150, height: 20, opacity: 1 }, wallpaper: "" })
    FileView {
        path: Quickshell.env("HOME") + "/.config/personal-desktop/appearance/active.json"
        onLoaded: {
            try { root.appearance = JSON.parse(text()) }
            catch (error) { console.warn("Lock appearance:", error) }
        }
    }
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
            property bool mediaOpen: false
            Connections { target: root; function onPlayerChanged() { if (!root.player) surface.mediaOpen = false } }
            Rectangle {
                anchors.fill: parent
                color: root.appearance.colors.background
                Image {
                    anchors.fill: parent
                    source: root.appearance.wallpaper ? "file://" + Quickshell.env("HOME") + "/" + root.appearance.wallpaper : ""
                    fillMode: Image.PreserveAspectCrop
                }
                Rectangle { anchors.fill: parent; color: "#44000000" }
                MouseArea { anchors.fill: parent; enabled: surface.mediaOpen; onClicked: { surface.mediaOpen = false; field.forceActiveFocus() } }
                Rectangle {
                    id: island
                    z: 10
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width * 0.85, surface.mediaOpen ? Math.max(400, root.appearance.panel.islandWidth || 150) : Math.max(100, root.appearance.panel.islandWidth || 150))
                    height: surface.mediaOpen ? mediaPanel.implicitHeight + 48 : Math.max(20, root.appearance.panel.height || 20)
                    Behavior on height { NumberAnimation { duration: 180 } }
                    Behavior on width { NumberAnimation { duration: 180 } }
                    color: "transparent"
                    LockIslandBackground {
                        anchors.fill: parent
                        fill: Qt.alpha(root.appearance.components?.island?.colors?.background ?? root.appearance.colors.background, root.appearance.panel.opacity ?? 1)
                        corner: Math.min(20, (root.appearance.panel.height || 20) / 2)
                        notchRadius: root.appearance.panel.notchRadius ?? 8
                    }
                    Item {
                        id: header
                        width: parent.width
                        height: Math.max(20, root.appearance.panel.height || 20)
                        Text { anchors.centerIn: parent; text: "󰌾"; color: root.appearance.colors.text; font.family: root.appearance.style.fontMono; font.pixelSize: 16 }
                        Text { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width / 2 - 30; elide: Text.ElideRight; text: root.player?.trackTitle || ""; color: root.appearance.colors.text; font.pixelSize: Math.max(10, header.height - 8) }
                        MouseArea { anchors.fill: parent; enabled: root.player !== null; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: surface.mediaOpen = !surface.mediaOpen }
                    }
                    Column {
                        id: mediaPanel
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: header.bottom
                        anchors.topMargin: 12
                        visible: surface.mediaOpen && root.player !== null
                        spacing: 8
                        Image { anchors.horizontalCenter: parent.horizontalCenter; width: 100; height: 100; source: root.player?.trackArtUrl || ""; fillMode: Image.PreserveAspectFit; visible: status === Image.Ready }
                        Text { width: island.width - 32; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.player?.trackTitle || ""; color: root.appearance.colors.text; font.pixelSize: 22 }
                        Text { width: island.width - 32; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.player?.trackArtist || ""; color: root.appearance.colors.textMuted; font.pixelSize: 16 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 24
                            Repeater {
                                model: ["󰒮", root.player?.isPlaying ? "󰏤" : "󰐊", "󰒭"]
                                Text {
                                    required property int index
                                    required property string modelData
                                    text: modelData
                                    font.family: root.appearance.style.fontMono
                                    font.pixelSize: 30
                                    color: root.appearance.colors.text
                                    opacity: control.enabled ? 1 : 0.3
                                    MouseArea { id: control; anchors.fill: parent; enabled: index === 0 ? (root.player?.canGoPrevious ?? false) : index === 1 ? (root.player?.canTogglePlaying ?? false) : (root.player?.canGoNext ?? false); cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: { if (!root.player) return; if (index === 0) root.player.previous(); else if (index === 1) root.player.togglePlaying(); else root.player.next() } }
                                }
                            }
                        }
                    }

                }
                SystemClock { id: clock; precision: SystemClock.Minutes }
                Column {
                    anchors.centerIn: parent
                    z: 1
                    spacing: 16
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(clock.date, "hh:mm")
                        font.family: root.appearance.style.fontFamily
                        font.pixelSize: 112
                        font.weight: Font.DemiBold
                        color: root.appearance.colors.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(clock.date, "dddd, d MMMM")
                        font.pixelSize: 26
                        color: root.appearance.colors.text
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320; height: 54; radius: 27
                        color: root.appearance.colors.surface
                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.margins: 12
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: root.appearance.colors.text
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
                        Text { anchors.centerIn: parent; visible: field.text.length === 0; text: "Password"; color: root.appearance.colors.textMuted }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.message; color: root.appearance.colors.red; visible: text !== "" }

                }
            }
        }
        onSecureStateChanged: if (secure && !pam.active) pam.start()
    }
}
