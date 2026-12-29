import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "../components" as UI

ColumnLayout {
    id: root
    required property var profile
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property var nodes: Pipewire.nodes.values.filter(n=>!!n)
    readonly property var outputs: nodes.filter(n=>n.isSink && !n.isStream && n.audio)
    readonly property var inputs: nodes.filter(n=>!n.isSink && !n.isStream && n.audio && n.properties?.["media.class"]==="Audio/Source")
    readonly property var streams: nodes.filter(n=>n.isStream && n.ready && n.audio && n.properties?.["media.class"]==="Stream/Output/Audio")
    spacing: Math.max(2,tokens.padding)
    PwObjectTracker {
        objects: root.visible ? root.nodes : []
    }
    UI.DesktopText {
        Layout.fillWidth: true
        text: "Audio changes take effect immediately."
        color: root.colors.textMuted
        font.family: root.tokens.fontFamily
        font.pixelSize: root.tokens.terminalFontSize
    }
    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        contentWidth: width
        contentHeight: groups.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: groups
            width: parent.width
            spacing: root.spacing
            Repeater {
                model: [{title:"Output devices",nodes:root.outputs,kind:"output"},
                        {title:"Input devices",nodes:root.inputs,kind:"input"},
                        {title:"Application streams",nodes:root.streams,kind:"stream"}]
                ColumnLayout {
                    id: group
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: root.spacing
                    UI.DesktopText {
                        Layout.fillWidth: true
                        text: group.modelData?.title ?? ""
                        font.bold: true
                        font.family: root.tokens.fontFamily
                        font.pixelSize: root.tokens.terminalFontSize
                        color: root.colors.text
                    }
                    UI.DesktopText {
                        visible: (group.modelData?.nodes?.length ?? 0)===0
                        Layout.fillWidth: true
                        text: "None available"
                        color: root.colors.textMuted
                        font.family: root.tokens.fontFamily
                        font.pixelSize: root.tokens.terminalFontSize
                    }
                    Repeater {
                        model: group.modelData?.nodes ?? []
                        Rectangle {
                            id: device
                            required property var modelData
                            readonly property var node: modelData
                            readonly property var metadata: node?.properties ?? ({})
                            readonly property string appName: metadata["application.name"] || node?.description || node?.name || "Application"
                            readonly property string mediaTitle: metadata["media.title"] || metadata["media.name"] || node?.description || node?.name || ""
                            readonly property var audio: node?.ready ? node.audio : null
                            readonly property bool isDefault: !!node && (group.modelData?.kind==="output" ? node===Pipewire.defaultAudioSink : node===Pipewire.defaultAudioSource)
                            Layout.fillWidth: true
                            implicitHeight: controls.implicitHeight + 2*root.tokens.padding
                            color: root.colors.surface
                            radius: root.tokens.radius
                            ColumnLayout {
                                id: controls
                                anchors.fill: parent
                                anchors.margins: root.tokens.padding
                                RowLayout {
                                    Layout.fillWidth: true
                                    Image {
                                        visible: group.modelData?.kind==="stream"
                                        Layout.preferredWidth: root.tokens.terminalFontSize * 1.5
                                        Layout.preferredHeight: Layout.preferredWidth
                                        source: visible ? Quickshell.iconPath(device.metadata["application.icon-name"] || device.metadata["application.process.binary"] || "audio-x-generic", "audio-x-generic") : ""
                                    }
                                    UI.DesktopText {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: group.modelData?.kind==="stream" ? device.appName : (device.node?.description || device.node?.name || "Audio device")
                                        color: root.colors.text
                                        font.family: root.tokens.fontFamily
                                        font.pixelSize: root.tokens.terminalFontSize
                                        wrapMode: Text.Wrap
                                    }
                                    UI.Button {
                                        visible: group.modelData?.kind!=="stream"
                                        appearance: root.profile
                                        text: device.isDefault ? "Default" : "Set default"
                                        enabled: !!device.audio && !device.isDefault
                                        onClicked: {
                                            if (!device.node || !device.audio) return
                                            if (group.modelData?.kind==="output") Pipewire.preferredDefaultAudioSink=device.node
                                            else if (group.modelData?.kind==="input") Pipewire.preferredDefaultAudioSource=device.node
                                        }
                                    }
                                    UI.Button {
                                        appearance: root.profile
                                        text: device.audio?.muted ? "Unmute" : "Mute"
                                        enabled: !!device.audio
                                        onClicked: if (device.audio) device.audio.muted=!device.audio.muted
                                    }
                                }
                                UI.DesktopText {
                                    visible: group.modelData?.kind==="stream"
                                    Layout.fillWidth: true
                                    text: device.mediaTitle && device.mediaTitle !== device.appName ? device.mediaTitle : "Media title unavailable"
                                    color: root.colors.textMuted
                                    font.family: root.tokens.fontFamily
                                    font.pixelSize: root.tokens.terminalFontSize
                                    wrapMode: Text.Wrap
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    UI.Slider {
                                        Layout.fillWidth: true
                                        appearance: root.profile
                                        from: 0; to: 1; stepSize: 0.01
                                        enabled: !!device.audio
                                        value: Math.min(1,device.audio?.volume ?? 0)
                                        onMoved: if (device.audio) device.audio.volume=value
                                    }
                                    UI.DesktopText {
                                        text: Math.round((device.audio?.volume ?? 0)*100)+"%"
                                        font.family: root.tokens.fontFamily
                                        font.pixelSize: root.tokens.terminalFontSize
                                        color: root.colors.textMuted
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
