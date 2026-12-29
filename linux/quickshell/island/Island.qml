import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "../core"
import "../components" as UI

// The resting clock face. No simulated activity indicators.
Item {
    id: root
    required property date clock
    property string layoutName: ""
    property bool expanded: false
    property bool launcherOpen: false
    property bool recording: false
    property string elapsedLabel: "00:00"
    signal stopRecording()
    signal toggleMedia()
    property var spectrumLevels: Array(16).fill(0)
    readonly property bool spectrumActive: (mediaCompact || mediaOpen) && (player?.isPlaying ?? false) && Quickshell.env("CONFIGS_SHELL_TEST") !== "1"
    onSpectrumActiveChanged: if (!spectrumActive) spectrumLevels = Array(16).fill(0)
    Process {
        command: ["cava", "-p", Quickshell.shellPath("scripts/cava.conf")]
        running: root.spectrumActive
        stdout: SplitParser {
            onRead: line => {
                const fields = line.split(";")
                const next = Array.from({length: 16}, (_, i) => Math.max(0, Math.min(1, (Number(fields[i]) || 0) / 100)))
                if (next.some((v,i) => v !== root.spectrumLevels[i])) root.spectrumLevels = next
            }
        }
    }
    function mediaTime(seconds) {
        const total = Math.max(0, Math.floor(Number(seconds) || 0))
        return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0")
    }
    property bool mediaOpen: false
    readonly property var players: Mpris.players.values.filter(p => p.isPlaying || (p.trackTitle ?? "") !== "")
    readonly property var player: players.find(p => p.isPlaying) ?? players.find(p => p.canControl) ?? null
    readonly property bool mediaAvailable: player !== null
    readonly property bool mediaCompact: mediaAvailable && !expanded && !recording && layoutName === ""
    readonly property var profile: Settings.componentStyle("island")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property bool custom: !!Settings.appearance.components.island
    readonly property real corner: Math.min(height / 2, Settings.styleOverride("island","radius") ? tokens.radius : Settings.panel.height / 2)
    readonly property real opacityValue: Settings.panelStyleOverride("island","backgroundOpacity","opacity") ? tokens.backgroundOpacity : Settings.panel.opacity

    readonly property real clockPixels: Math.max(1, Math.min(height-2, Settings.panelStyleOverride("island","terminalFontSize","clockFontPixels") ? tokens.terminalFontSize*1.3 : Settings.panel.clockFontPixels))
    readonly property real datePixels: Math.max(1, Math.min(height-2, Settings.panelStyleOverride("island","terminalFontSize","dateFontPixels") ? tokens.terminalFontSize : Settings.panel.dateFontPixels))

    Rectangle {
        anchors.fill: parent
        radius: root.corner
        topLeftRadius: 0
        topRightRadius: 0
        color: Qt.alpha(root.colors.background, root.opacityValue)
        border.width:Settings.styleOverride("island","borderWidth") ? Math.min(root.height/2,root.tokens.borderWidth) : 0
        border.color:root.colors.border
    }
    // Small outward concave fillets join the attached island to the top edge.
    // Only redraw when geometry or theme changes, never per frame.
    Repeater {
        model: [false, true]
        Shape {
            id: fillet
            required property bool modelData
            width: Math.min(Settings.panel.notchRadius, root.corner)
            height: width
            x: modelData ? root.width : -width
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: Qt.alpha(root.colors.background, root.opacityValue)
                startX: fillet.modelData ? 0 : fillet.width
                startY: 0
                PathLine { x: fillet.modelData ? fillet.width : 0; y: 0 }
                PathArc { radiusX: fillet.width; radiusY: fillet.height; direction: fillet.modelData ? PathArc.Counterclockwise : PathArc.Clockwise; x: fillet.modelData ? 0 : fillet.width; y: fillet.height }
                PathLine { x: fillet.modelData ? 0 : fillet.width; y: 0 }
            }
        }
    }
    Row {
        id: clockRow
        anchors.centerIn: parent
        opacity: !root.expanded && !root.recording && !root.mediaCompact ? 1 : 0
        visible: opacity > 0 && !root.launcherOpen
        Behavior on opacity { NumberAnimation { duration: root.tokens.animationMs; easing.type: Motion.curve } }
        spacing: Settings.panel.spacing
        Text {
            id: layoutLabel
            anchors.verticalCenter: parent.verticalCenter
            visible: root.layoutName.length > 0
            text: root.layoutName.charAt(0).toUpperCase() + root.layoutName.slice(1)
            font.family: root.tokens.fontFamily
            font.pixelSize: root.datePixels
            color: root.colors.accent
        }
        Text {
            id: timeLabel
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(root.clock, Settings.panel.clockFormat)
            font.family: root.tokens.fontFamily
            font.pixelSize: root.clockPixels
            font.weight: Font.DemiBold
            color: root.colors.text
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: timeLabel.implicitWidth + clockRow.spacing + implicitWidth + (layoutLabel.visible ? layoutLabel.implicitWidth + clockRow.spacing : 0) <= root.width - 8
            text: Qt.formatDateTime(root.clock, Settings.panel.dateFormat)
            font.family: root.tokens.fontFamily
            font.pixelSize: root.datePixels
            color: root.colors.textMuted
        }
    }
    Row {
        anchors.centerIn: parent
        opacity: root.recording && !root.expanded ? 1 : 0
        visible: opacity > 0 && !root.launcherOpen
        enabled: !root.expanded
        Behavior on opacity { NumberAnimation { duration: root.tokens.animationMs; easing.type: Motion.curve } }
        spacing: Settings.panel.spacing
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(6, Settings.panel.workspaceDot)
            height: width
            radius: width / 2
            color: root.colors.red
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.elapsedLabel
            font.family: root.tokens.fontMono
            font.pixelSize: root.clockPixels
            font.weight: Font.DemiBold
            color: root.colors.text
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰓛"
            font.family: root.tokens.fontMono
            font.pixelSize: root.clockPixels
            color: stopPointer.containsMouse ? root.colors.accent : root.colors.textMuted
            MouseArea {
                id: stopPointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.stopRecording()
            }
        }
    }
    Item {
        anchors.centerIn: parent
        height: Settings.panel.height
        width: Math.max(0, root.width - 2 * root.tokens.padding)
        opacity: root.mediaCompact ? 1 : 0
        visible: opacity > 0 && !root.launcherOpen
        enabled: root.mediaCompact
        Behavior on opacity { NumberAnimation { duration: root.tokens.animationMs; easing.type: Motion.curve } }
        Row {
            id: mediaDateTime
            anchors.centerIn: parent
            spacing: Settings.panel.spacing
            Text {
                id: mediaClock
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(root.clock, Settings.panel.clockFormat)
                font.family: root.tokens.fontFamily
                font.pixelSize: root.clockPixels
                font.weight: Font.DemiBold
                color: root.colors.text
            }
            Text {
                id: mediaDate
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(root.clock, Settings.panel.dateFormat)
                font.family: root.tokens.fontFamily
                font.pixelSize: root.datePixels
                color: root.colors.textMuted
            }
        }
        Row {
            anchors.left: parent.left
            anchors.right: mediaDateTime.left
            anchors.rightMargin: Settings.panel.spacing
            height: parent.height
            spacing: Settings.panel.spacing
            ClippingRectangle {
                id: compactArt
                width: Math.max(1, Settings.panel.height - 6)
                height: width
                radius: Math.min(width / 2, root.tokens.radius)
                color: root.colors.surface
                anchors.verticalCenter: parent.verticalCenter
                Image {
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                }
            }
            Item {
                id: titleViewport
                width: Math.max(0, parent.width - compactArt.width - parent.spacing)
                height: parent.height
                clip: true
                Text {
                    id: trackText
                    anchors.verticalCenter: parent.verticalCenter
                    text: [root.player?.trackTitle, root.player?.trackArtist].filter(Boolean).join(" · ")
                    font.family: root.tokens.fontFamily
                    font.pixelSize: root.datePixels
                    color: root.colors.text
                    x: 0
                    SequentialAnimation on x {
                        running: root.mediaCompact && trackText.implicitWidth > titleViewport.width && titleViewport.width > 0
                        loops: Animation.Infinite
                        onStopped: trackText.x = 0
                        PauseAnimation { duration: 1200 }
                        NumberAnimation { from: 0; to: Math.min(0, titleViewport.width - trackText.implicitWidth); duration: Math.max(500, (trackText.implicitWidth - titleViewport.width) * 35) }
                        PauseAnimation { duration: 1200 }
                        NumberAnimation { to: 0; duration: root.tokens.animationMs }
                    }
                }
            }
        }
        Item {
            anchors.left: mediaDateTime.right
            anchors.right: parent.right
            anchors.leftMargin: Settings.panel.spacing
            height: parent.height
            UI.Spectrum {
                id: mediaMark
                anchors.centerIn: parent
                implicitWidth: Settings.panel.height * 1.8
                width: parent.width
                height: Settings.panel.height * 0.35
                levels: root.spectrumLevels
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleMedia() }
    }
    Item {
        anchors.fill: parent
        anchors.margins: root.tokens.padding
        clip: true
        visible: opacity > 0 && !root.launcherOpen
        opacity: root.mediaOpen ? 1 : 0
        enabled: root.mediaOpen
        Behavior on opacity { NumberAnimation { duration: root.tokens.animationMs; easing.type: Motion.curve } }
        Timer {
            interval: 250
            repeat: true
            running: root.mediaOpen && (root.player?.isPlaying ?? false)
            onTriggered: root.player?.positionChanged()
        }
        Row {
            anchors.fill: parent
            spacing: root.tokens.padding
            Image {
                width: Math.min(parent.height, parent.width * 0.35)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: root.player?.trackArtUrl ?? ""
                sourceSize.width: 600
                sourceSize.height: 600
                smooth: true
                mipmap: true
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
            }
            Column {
                width: Math.max(0, parent.width - parent.children[0].width - parent.spacing)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.tokens.padding
                Text {
                    width: parent.width
                    text: root.player?.trackTitle ?? ""
                    elide: Text.ElideRight
                    font.family: root.tokens.fontFamily
                    font.pixelSize: root.tokens.terminalFontSize * 1.5
                    font.weight: Font.DemiBold
                    color: root.colors.text
                }
                Text {
                    width: parent.width
                    text: root.player?.trackArtist ?? ""
                    elide: Text.ElideRight
                    font.family: root.tokens.fontFamily
                    font.pixelSize: root.tokens.terminalFontSize
                    color: root.colors.textMuted
                }
                Item {
                    width: parent.width
                    height: Math.max(root.tokens.terminalFontSize, root.tokens.borderWidth)
                    visible: (root.player?.length ?? 0) > 0 && (root.player?.length ?? 0) < 86400
                    Rectangle {
                        id: seekTrack
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: Math.max(4, root.tokens.borderWidth)
                        radius: height / 2
                        color: root.colors.surface
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, (root.player?.position ?? 0) / Math.max(1, root.player?.length ?? 1)))
                            height: parent.height
                            radius: parent.radius
                            color: root.colors.accent
                        }
                        Rectangle {
                            visible: seekPointer.containsMouse
                            width: Math.max(2, root.tokens.borderWidth)
                            height: parent.height
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, seekPointer.mouseX - width / 2))
                            radius: width / 2
                            color: root.colors.text
                        }
                    }
                    MouseArea {
                        id: seekPointer
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: root.player?.canSeek ?? false
                        function seekAt(x) {
                            if (root.player && root.player.canSeek && width > 0)
                                root.player.position = Math.max(0, Math.min(1, x / width)) * root.player.length
                        }
                        preventStealing: true
                        onPressed: mouse => seekAt(mouse.x)
                        onPositionChanged: mouse => { if (pressed) seekAt(mouse.x) }
                        onReleased: mouse => seekAt(mouse.x)
                    }
                    UI.ThemeTooltip {
                        visible: seekPointer.containsMouse
                        text: root.mediaTime(Math.max(0, Math.min(1, seekPointer.mouseX / Math.max(1, seekPointer.width))) * (root.player?.length ?? 0))
                        x: Math.max(0, Math.min(parent.width - width, seekPointer.mouseX - width / 2))
                    }
                }
                Item {
                    width: parent.width
                    height: Math.max(elapsed.implicitHeight, duration.implicitHeight)
                    visible: (root.player?.length ?? 0) > 0 && (root.player?.length ?? 0) < 86400
                    Text {
                        id: elapsed
                        anchors.left: parent.left
                        text: root.mediaTime(root.player?.position ?? 0)
                        font.family: root.tokens.fontMono
                        font.pixelSize: root.datePixels
                        color: root.colors.textMuted
                    }
                    Text {
                        id: duration
                        anchors.right: parent.right
                        text: root.mediaTime(root.player?.length ?? 0)
                        font.family: root.tokens.fontMono
                        font.pixelSize: root.datePixels
                        color: root.colors.textMuted
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.tokens.padding
                    Repeater {
                        model: ["previous", "toggle", "next"]
                        Rectangle {
                            required property string modelData
                            width: root.tokens.terminalFontSize * 3
                            height: width
                            radius: Math.min(width / 2, Settings.componentStyle("hover").style.radius)
                            color: pointer.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : modelData === "toggle" ? root.colors.accent : "transparent"
                            opacity: pointer.enabled ? 1 : 0.4
                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData === "previous" ? "󰒮" : parent.modelData === "next" ? "󰒭" : root.player?.isPlaying ? "󰏤" : "󰐊"
                                font.family: root.tokens.fontMono
                                font.pixelSize: root.tokens.terminalFontSize * 1.5
                                color: parent.modelData === "toggle" && !pointer.containsMouse ? root.colors.accentText : root.colors.text
                            }
                            UI.ThemeTooltip {
                                visible: pointer.containsMouse && pointer.enabled
                                text: parent.modelData === "previous" ? "Previous" : parent.modelData === "next" ? "Next" : root.player?.isPlaying ? "Pause" : "Play"
                            }
                            MouseArea {
                                id: pointer
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: parent.modelData === "previous" ? (root.player?.canGoPrevious ?? false) : parent.modelData === "next" ? (root.player?.canGoNext ?? false) : (root.player?.canTogglePlaying ?? false)
                                onClicked: {
                                    if (parent.modelData === "previous") root.player.previous()
                                    else if (parent.modelData === "next") root.player.next()
                                    else root.player.togglePlaying()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
