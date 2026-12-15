import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: controls
    required property var theme
    required property var system
    property string section: "audio"
    property Component displayComponent: null
    signal menuRequested(string name)
    signal sectionRequested(string section)
    spacing: 8

    function focusSection() {
        const index = ["audio", "network", "bluetooth", "display"].indexOf(section);
        sections.itemAt(Math.max(0, index))?.forceActiveFocus();
    }

    component Label: Text {
        Layout.fillWidth: true
        color: controls.theme.foreground
        font.family: controls.theme.font
        font.pointSize: controls.theme.size
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    RowLayout {
        Layout.fillWidth: true
        Repeater {
            id: sections
            model: [
                { name: "audio", label: qsTr("Audio") },
                { name: "network", label: qsTr("Network") },
                { name: "bluetooth", label: qsTr("Bluetooth") },
                { name: "display", label: qsTr("Display") }
            ]
            BarButton {
                theme: controls.theme
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: modelData.label
                selected: controls.section === modelData.name
                onClicked: controls.sectionRequested(modelData.name)
            }
        }
    }

    Flickable {
        id: body
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: width
        contentHeight: sectionBody.implicitHeight
        implicitHeight: Math.min(controls.section === "display" ? 570 : 202, contentHeight)
        boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: sectionBody
            width: body.width
            sourceComponent: controls.section === "network" ? networks
                : controls.section === "bluetooth" ? bluetooth : controls.section === "display" ? controls.displayComponent : audio
            onLoaded: body.contentY = 0
        }
    }

    RowLayout {
        Layout.fillWidth: true
        BarButton { theme: controls.theme; label: qsTr("Themes"); onClicked: controls.menuRequested("themes") }
        BarButton { theme: controls.theme; label: qsTr("Power"); onClicked: controls.menuRequested("power") }
        BarButton { theme: controls.theme; label: qsTr("Notifications"); onClicked: controls.menuRequested("notes") }
        BarButton { theme: controls.theme; label: qsTr("Tools"); onClicked: controls.menuRequested("tools") }
    }

    Component {
        id: audio
        ColumnLayout {
            readonly property var outputAudio: controls.system.audio
            readonly property var microphone: controls.system.microphone

            Label {
                text: outputAudio ? qsTr("Output · %1").arg(controls.system.output.description) : qsTr("No audio output")
            }
            RowLayout {
                enabled: !!outputAudio
                BarButton { theme: controls.theme; label: "−"; Accessible.name: qsTr("Lower volume"); onClicked: controls.system.shiftVolume(-0.05) }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: controls.theme.radius
                    color: controls.theme.surface
                    Rectangle {
                        height: parent.height
                        width: parent.width * Math.min(1, outputAudio?.volume ?? 0)
                        color: outputAudio?.muted ? controls.theme.muted : controls.theme.accent
                        radius: parent.radius
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        function adjust(x) {
                            if (outputAudio && parent.width > 0)
                                if(controls.system.setVolume) controls.system.setVolume((x-6)/parent.width);
                                else outputAudio.volume = Math.max(0, Math.min(1, (x - 6) / parent.width));
                        }
                        onPressed: mouse => adjust(mouse.x)
                        onPositionChanged: mouse => { if (pressed) adjust(mouse.x); }
                        onWheel: event => controls.system.shiftVolume(Math.sign(event.angleDelta.y) * 0.05)
                    }
                }
                BarButton { theme: controls.theme; label: "+"; Accessible.name: qsTr("Raise volume"); onClicked: controls.system.shiftVolume(0.05) }
                Label { Layout.fillWidth: false; text: qsTr("%1%").arg(Math.round((outputAudio?.volume ?? 0) * 100)) }
                BarButton { theme: controls.theme; label: outputAudio?.muted ? qsTr("Unmute") : qsTr("Mute"); onClicked: controls.system.toggleMute() }
            }
            Repeater {
                id: outputs
                model: controls.system.audioDevices(true)
                BarButton {
                    theme: controls.theme
                    required property var modelData
                    visible: outputs.count > 1
                    Layout.fillWidth: true
                    label: modelData.description || modelData.name
                    selected: modelData === controls.system.output
                    onClicked: controls.system.setAudioDevice(modelData, true)
                }
            }
            RowLayout {
                Label {
                    text: microphone ? qsTr("Input · %1").arg(controls.system.input.description) : qsTr("No audio input")
                }
                BarButton {
                    theme: controls.theme
                    visible: !!microphone
                    label: microphone?.muted ? qsTr("Unmute mic") : qsTr("Mute mic")
                    onClicked: controls.system.toggleMicrophone()
                }
            }
            Repeater {
                id: inputs
                model: controls.system.audioDevices(false)
                BarButton {
                    theme: controls.theme
                    required property var modelData
                    visible: inputs.count > 1
                    Layout.fillWidth: true
                    label: modelData.description || modelData.name
                    selected: modelData === controls.system.input
                    onClicked: controls.system.setAudioDevice(modelData, false)
                }
            }
        }
    }

    Component {
        id: networks
        ColumnLayout {
            id: networkPage
            property bool confirmOff: false
            property var pendingNetwork: null
            readonly property var wifi: controls.system.wifi
            readonly property bool enabledRadio: controls.system.wifiEnabled && controls.system.wifiHardwareEnabled

            Label {
                text: controls.system.networkStatus === "unavailable" ? qsTr("Network unavailable")
                    : controls.system.ethernetConnected ? qsTr("Ethernet connected")
                    : qsTr("Ethernet disconnected")
            }
            RowLayout {
                Label {
                    text: !networkPage.wifi ? qsTr("No Wi-Fi adapter")
                        : !controls.system.wifiHardwareEnabled ? qsTr("Wi-Fi blocked")
                        : !controls.system.wifiEnabled ? qsTr("Wi-Fi disabled")
                        : networkPage.wifi.connected ? qsTr("Wi-Fi connected") : qsTr("Wi-Fi disconnected")
                }
                BarButton {
                    theme: controls.theme
                    visible: !!networkPage.wifi
                    enabled: controls.system.wifiHardwareEnabled
                    label: controls.system.wifiEnabled ? qsTr("Disable Wi-Fi") : qsTr("Enable Wi-Fi")
                    onClicked: {
                        if (controls.system.wifiEnabled && networkPage.wifi?.connected)
                            networkPage.confirmOff = true;
                        else controls.system.setWifi(!controls.system.wifiEnabled);
                    }
                }
            }
            Repeater {
                model: networkPage.enabledRadio ? Array.from(networkPage.wifi?.networks.values ?? []).filter(network => network.known) : []
                BarButton {
                    theme: controls.theme
                    required property var modelData
                    Layout.fillWidth: true
                    label: modelData.name
                    selected: modelData.connected
                    enabled: !modelData.connected && !modelData.stateChanging
                    onClicked: {
                        if (networkPage.wifi?.connected) networkPage.pendingNetwork = modelData;
                        else modelData.connect();
                    }
                }
            }
            RowLayout {
                visible: networkPage.confirmOff || !!networkPage.pendingNetwork
                Label {
                    text: networkPage.confirmOff ? qsTr("Disconnect Wi-Fi?")
                        : qsTr("Switch to %1?").arg(networkPage.pendingNetwork?.name ?? "")
                }
                BarButton {
                    theme: controls.theme
                    label: qsTr("Cancel")
                    onClicked: {
                        networkPage.confirmOff = false;
                        networkPage.pendingNetwork = null;
                    }
                }
                BarButton {
                    theme: controls.theme
                    label: qsTr("Confirm")
                    onClicked: {
                        if (networkPage.confirmOff) controls.system.setWifi(false);
                        else networkPage.pendingNetwork?.connect();
                        networkPage.confirmOff = false;
                        networkPage.pendingNetwork = null;
                    }
                }
            }
        }
    }

    Component {
        id: bluetooth
        ColumnLayout {
            readonly property var adapter: controls.system.adapter
            RowLayout {
                Label {
                    text: !adapter ? qsTr("No Bluetooth adapter") : !adapter.enabled ? qsTr("Bluetooth disabled")
                        : controls.system.bluetoothStatus === "connected" ? qsTr("Bluetooth connected") : qsTr("Bluetooth disconnected")
                }
                BarButton {
                    theme: controls.theme
                    visible: !!adapter
                    label: adapter?.enabled ? qsTr("Disable Bluetooth") : qsTr("Enable Bluetooth")
                    onClicked: if (adapter) controls.system.setBluetooth(!adapter.enabled)
                }
            }
            Repeater {
                model: adapter?.enabled ? controls.system.bluetoothDevices.filter(device => device.paired && !device.blocked) : []
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Label { text: modelData.name || modelData.deviceName }
                    BarButton {
                        theme: controls.theme
                        label: modelData.connected ? qsTr("Disconnect") : qsTr("Connect")
                        onClicked: {
                            if (modelData.connected) modelData.disconnect();
                            else modelData.connect();
                        }
                    }
                }
            }
        }
    }
}
