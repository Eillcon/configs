import QtQuick

// SDDM owns authentication. Only the appearance is shared with the session locker.
Rectangle {
    id: root
    width: 1280
    height: 800
    Appearance { id: appearance }
    readonly property var colors: appearance.data.colors
    readonly property var tokens: appearance.data.style
    readonly property var panel: appearance.data.panel
    readonly property var island: appearance.island
    property date now: new Date()
    property bool busy: false
    property string message: ""
    property string pendingPower: ""
    color: colors.background

    function login() {
        if (busy) return
        const name = user.editText.trim()
        if (!name || session.currentIndex < 0) {
            message = !name ? "Select or enter a user" : "No session selected"
            if (!name) user.forceActiveFocus()
            return
        }
        busy = true
        message = ""
        sddm.login(name, field.text, session.currentIndex)
        field.clear()
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.message = "Authentication failed"
            field.forceActiveFocus()
        }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    Image {
        anchors.fill: parent
        source: "wallpaper.webp"
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: "#44000000" }
    MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus() }

    IslandBackground {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.panel.islandWidth, Math.max(1, parent.width * 0.42))
        height: root.panel.height
        fill: Qt.alpha(root.island.colors.background, root.island.opacity)
        corner: root.island.corner
        notchRadius: root.panel.notchRadius
        outlineWidth: root.island.outline
        outlineColor: root.island.colors.border
        Text {
            anchors.centerIn: parent
            text: "󰌾"
            font.family: root.island.style.fontMono
            font.pixelSize: root.island.clockPixels
            font.weight: Font.DemiBold
            color: root.island.colors.text
        }
    }

    // Same clock/date/password geometry and typography as lock-trial/shell.qml.
    Column {
        anchors.centerIn: parent
        spacing: 16
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "hh:mm")
            font.family: root.tokens.fontFamily
            font.pixelSize: 112
            font.weight: Font.DemiBold
            color: root.colors.text
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(root.now, "dddd, d MMMM")
            font.pixelSize: 26
            color: root.colors.text
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320; height: 54
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: root.colors.surface
                opacity: field.text.length > 0 || root.busy ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.island.style.animationMs; easing.type: Easing.OutQuint } }
            }
            // Hide only the background, not the focusable input.
            TextInput {
                id: field
                anchors.fill: parent
                anchors.margins: 12
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                color: root.colors.text
                font.family: root.tokens.fontFamily
                font.pixelSize: 22
                font.letterSpacing: 5
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                cursorVisible: activeFocus && text.length > 0
                enabled: !root.busy
                focus: true
                activeFocusOnTab: true
                onAccepted: root.login()
                Keys.onEscapePressed: clear()
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.message
            color: root.colors.red
            visible: text !== ""
        }
    }

    // A separate login-only bar; never access a logged-in user's session or media.
    Rectangle {
        id: bar
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(8, root.tokens.padding)
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 2 * anchors.bottomMargin, Array.from(controls.children).reduce((sum, child) => sum + (child.visible ? child.width + controls.spacing : 0), 0) + 2 * root.tokens.padding)
        height: controls.implicitHeight + 2 * root.tokens.padding
        radius: root.tokens.radius
        color: Qt.alpha(root.colors.background, root.island.opacity)
        Flow {
            id: controls
            anchors.centerIn: parent
            width: Math.max(1, bar.width - 2 * root.tokens.padding)
            spacing: Math.max(2, root.panel.spacing)
            Choice {
                id: user
                tokens: root.tokens; colors: root.colors
                width: 150
                model: userModel
                textRole: "name"
                editable: true
                currentIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : (count > 0 ? 0 : -1)
                enabled: !root.busy
                onActivated: { field.clear(); field.forceActiveFocus() }
                onAccepted: { field.clear(); field.forceActiveFocus() }
            }
            Choice {
                id: session
                tokens: root.tokens; colors: root.colors
                width: 190
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : (count > 0 ? 0 : -1)
                enabled: !root.busy
                onActivated: field.forceActiveFocus()
            }
            Choice {
                id: layout
                tokens: root.tokens; colors: root.colors
                width: 100
                model: Array.from(keyboard.layouts, entry => entry.shortName)
                currentIndex: keyboard.currentLayout
                visible: keyboard.enabled && count > 0
                enabled: !root.busy
                onActivated: {
                    keyboard.currentLayout = currentIndex
                    field.forceActiveFocus()
                }
            }
            Action {
                tokens: root.tokens; colors: root.colors
                text: "Sign in"
                enabled: !root.busy
                onClicked: root.login()
            }
            Action {
                tokens: root.tokens; colors: root.colors
                text: root.pendingPower === "suspend" ? "Confirm sleep" : "Sleep"
                visible: sddm.canSuspend
                enabled: !root.busy
                onClicked: {
                    if (root.pendingPower === "suspend") { root.pendingPower = ""; sddm.suspend() }
                    else root.pendingPower = "suspend"
                }
            }
            Action {
                tokens: root.tokens; colors: root.colors
                text: root.pendingPower === "reboot" ? "Confirm restart" : "Restart"
                visible: sddm.canReboot
                enabled: !root.busy
                onClicked: {
                    if (root.pendingPower === "reboot") { root.pendingPower = ""; sddm.reboot() }
                    else root.pendingPower = "reboot"
                }
            }
            Action {
                tokens: root.tokens; colors: root.colors
                text: root.pendingPower === "off" ? "Confirm shutdown" : "Shut down"
                visible: sddm.canPowerOff
                enabled: !root.busy
                onClicked: {
                    if (root.pendingPower === "off") { root.pendingPower = ""; sddm.powerOff() }
                    else root.pendingPower = "off"
                }
            }
        }
    }
    Timer {
        interval: 5000
        running: root.pendingPower !== ""
        onTriggered: root.pendingPower = ""
    }
    Component.onCompleted: {
        if (user.editText.length > 0) field.forceActiveFocus()
        else user.forceActiveFocus()
    }
}
