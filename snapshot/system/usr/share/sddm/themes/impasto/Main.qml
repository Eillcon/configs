// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   M A I N                                                                │
// │   sddm login screen                                                      │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

import "components"

// No `import SDDM`: that is the Qt5 module, and under Qt6 the theme fails to
// load. `sddm`, `userModel`, `sessionModel` and `keyboard` are context
// properties.

// The lock screen over a painting instead of the desktop, blurred the same
// way. At rest the clock alone; a key or a click wakes it, and the account,
// the field and the power and session controls come in underneath. Escape or
// a while untouched sends them away again.
Rectangle {
    id: root

    color: Theme.island

    // ── BACKGROUND ──────────────────────────────────────────────────────────
    //
    // Blurred like the lock screen's desktop, and darkened as a whole: the
    // painting is bright strokes edge to edge, and black capsules on a bright
    // ground read as holes.


    Item {
        width: Math.ceil(root.width / 2)
        height: Math.ceil(root.height / 2)
        scale: 2
        transformOrigin: Item.TopLeft
        layer.enabled: true
        layer.smooth: true

        Image {
            id: painting
            anchors.fill: parent
            source: "file:///var/lib/impasto/appearance/wallpaper"
            onStatusChanged: {
                if (status === Image.Error)
                    source = "active-wallpaper.webp"
            }
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(parent.width, parent.height)
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: painting
            blurEnabled: true
            blur: 1
            blurMax: 48
            blurMultiplier: 1
            autoPaddingEnabled: false
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.18
    }

    Item {
        id: island
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: 280
        height: 24

        readonly property real fillet: 8
        readonly property real corner: 12

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: Theme.glass

                startX: -island.fillet
                startY: 0

                PathQuad {
                    controlX: 0
                    controlY: 0
                    x: 0
                    y: island.fillet
                }

                PathLine {
                    x: 0
                    y: island.height - island.corner
                }

                PathQuad {
                    controlX: 0
                    controlY: island.height
                    x: island.corner
                    y: island.height
                }

                PathLine {
                    x: island.width - island.corner
                    y: island.height
                }

                PathQuad {
                    controlX: island.width
                    controlY: island.height
                    x: island.width
                    y: island.height - island.corner
                }

                PathLine {
                    x: island.width
                    y: island.fillet
                }

                PathQuad {
                    controlX: island.width
                    controlY: 0
                    x: island.width + island.fillet
                    y: 0
                }

                PathLine {
                    x: -island.fillet
                    y: 0
                }
            }
        }

        Text {
            anchors.centerIn: parent
            text: "󰌾"
            font.family: Theme.fontMono
            font.pixelSize: 16
            color: Theme.text
        }
    }

    // ── STATE ───────────────────────────────────────────────────────────────

    property bool authenticating: false
    property bool failed: false
    property string message: ""

    function attempt(password: string): void {
        if (root.authenticating)
            return
        root.authenticating = true
        root.failed = false
        root.message = ""
        sddm.login(account.userName, password, session.currentIndex)
    }

    Connections {
        target: sddm

        function onLoginSucceeded(): void {
            root.authenticating = false
            root.message = ""
        }

        // The field clears itself; clearing it here would fight its shake.
        function onLoginFailed(): void {
            root.authenticating = false
            root.failed = true
            root.message = qsTr("Wrong password")
        }

        function onInformationMessage(message: string): void {
            root.message = message
        }
    }

    // ── STAGES ──────────────────────────────────────────────────────────────

    // 0 at rest, 1 awake.
    property bool awake: false
    property real stage: root.awake ? 1 : 0

    Behavior on stage {
        NumberAnimation { duration: Theme.durationMorph; easing.type: Theme.easing }
    }

    function rouse(): void {
        root.awake = true
        drowse.restart()
    }

    function rest(): void {
        drowse.stop()
        account.expanded = false
        session.expanded = false
        account.clear()
        root.failed = false
        root.message = ""
        root.awake = false
    }

    // A screen left untouched goes back to its clock, unless a password is
    // being checked.
    Timer {
        id: drowse

        interval: 30000
        onTriggered: root.authenticating ? drowse.restart() : root.rest()
    }

    TapHandler {
        onTapped: {
            root.rouse()
            account.claim()
        }
    }

    // ── CLOCK ───────────────────────────────────────────────────────────────
    //
    // The lock screen's numbers: just above the middle at rest; awake, it
    // rises toward the top and steps back a little for the account.

    property date now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Item {
        id: face

        readonly property real restY: Math.round((root.height - clock.height) / 2 - 40)
        readonly property real awakeY: Math.min(face.restY, 170)

        anchors.horizontalCenter: parent.horizontalCenter
        y: face.restY
        width: clock.width
        height: clock.height
        scale: 1
        transformOrigin: Item.Top

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: false
            shadowBlur: 1
            shadowOpacity: 0.45
            shadowVerticalOffset: 3
            shadowColor: Theme.island
        }

        Clock {
            id: clock
            now: root.now
        }
    }

    // ── ACCOUNT ─────────────────────────────────────────────────────────────

    // Invisible at rest by opacity, never `visible`: the field inside holds
    // the keyboard from the start, so the first key is its first character.
    AccountPill {
        id: account

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 60 - 24 * (1 - root.stage)
        opacity: root.stage
        z: 2

        users: userModel
        currentIndex: userModel.lastIndex
        authenticating: root.authenticating
        failed: root.failed
        message: root.message
        capsLock: keyboard.capsLock
        awake: root.awake

        onSubmitted: password => root.attempt(password)
        onWoke: root.rouse()

        // `failed` is bound from here, so the pill only signals; assigning it
        // inside would break the binding.
        onDismissed: {
            root.failed = false
            root.message = ""
        }

        // Switching account discards the half-typed password.
        onChosen: {
            account.clear()
            root.failed = false
            root.message = ""
            account.claim()
        }

        // A list open closes first; otherwise the screen goes back to rest.
        onEscaped: {
            if (account.expanded || session.expanded) {
                account.expanded = false
                session.expanded = false
                return
            }
            root.rest()
        }

        // Focused from the start: the first key press is the first character.
        Component.onCompleted: account.claim()
    }

    // ── BATTERY ─────────────────────────────────────────────────────────────
    //
    // Top right, where the lock screen shows it.

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.top: parent.top
        anchors.topMargin: Theme.barTopMargin
        width: Theme.capsuleHeight
        height: Theme.capsuleHeight
        radius: Theme.radiusPill
        color: Theme.island
        visible: charge.available

        BatteryRing {
            id: charge

            anchors.centerIn: parent
            size: Theme.capsuleHeight
        }
    }

    // ── POWER AND SESSION ───────────────────────────────────────────────────
    //
    // Power bottom left, as on the lock screen; session bottom right. Only
    // while awake.

    PowerRow {
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        opacity: root.stage
        visible: opacity > 0

        canReboot: sddm.canReboot
        canPowerOff: sddm.canPowerOff

        onRebootRequested: sddm.reboot()
        onPowerOffRequested: sddm.powerOff()
    }

    SessionPicker {
        id: session

        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        opacity: root.stage
        visible: opacity > 0

        sessions: sessionModel
        currentIndex: sessionModel.lastIndex
    }
}
