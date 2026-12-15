import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

ColumnLayout {
    id: controls
    required property var theme
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    readonly property var devices: Array.from(Networking.devices.values)
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi)
    readonly property var adapter: Bluetooth.defaultAdapter
    spacing: 8

    PwObjectTracker { objects: controls.sink ? [controls.sink] : [] }

    component Label: Text {
        Layout.fillWidth: true
        color: controls.theme.foreground
        font.family: controls.theme.font
        font.pointSize: controls.theme.size
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    function volume(delta) {
        if (audio) audio.volume = Math.min(1, Math.max(0, audio.volume + delta));
    }
    Label {
        text: controls.audio ? "Output  ·  " + controls.sink.description : "No audio output"
    }
    RowLayout {
        enabled: !!controls.audio
        BarButton { theme: controls.theme; label: "−"; onClicked: controls.volume(-0.05) }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6
            radius: controls.theme.radius
            color: controls.theme.surface
            Rectangle {
                height: parent.height
                width: parent.width * Math.min(1, controls.audio?.volume ?? 0)
                color: controls.audio?.muted ? controls.theme.muted : controls.theme.accent
                radius: parent.radius
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                function adjust(x) {
                    if (controls.audio) controls.audio.volume = Math.max(0, Math.min(1, (x - 6) / parent.width));
                }
                onPressed: mouse => adjust(mouse.x)
                onPositionChanged: mouse => { if (pressed) adjust(mouse.x); }
                onWheel: event => controls.volume(Math.sign(event.angleDelta.y) * 0.05)
            }
        }
        BarButton { theme: controls.theme; label: "+"; onClicked: controls.volume(0.05) }
        Label { Layout.fillWidth: false; text: Math.round((controls.audio?.volume ?? 0) * 100) + "%" }
        BarButton {
            theme: controls.theme
            label: controls.audio?.muted ? "Unmute" : "Mute"
            onClicked: if (controls.audio) controls.audio.muted = !controls.audio.muted
        }
    }
    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: controls.theme.surface }
    RowLayout {
        Label {
            readonly property var connected: controls.devices.filter(d => d.connected)
            text: Networking.backend === NetworkBackendType.None ? "Network unavailable"
                : connected.length ? connected.map(d => (d.type === DeviceType.Wifi ? "Wi-Fi" : "Ethernet") + "  ·  " + d.name + " connected").join("    ")
                : "Network disconnected"
        }
        BarButton {
            theme: controls.theme
            visible: !!controls.wifi
            enabled: Networking.wifiHardwareEnabled
            label: !enabled ? "Wi-Fi blocked" : Networking.wifiEnabled ? "Disable Wi-Fi" : "Enable Wi-Fi"
            onClicked: {
                if (Networking.wifiEnabled && controls.wifi.connected) confirmWifi.visible = true;
                else Networking.wifiEnabled = !Networking.wifiEnabled;
            }
        }
    }
    RowLayout {
        id: confirmWifi
        visible: false
        Label { text: "Disconnect Wi-Fi?" }
        BarButton { theme: controls.theme; label: "Cancel"; onClicked: confirmWifi.visible = false }
        BarButton { theme: controls.theme; label: "Disconnect"; onClicked: { confirmWifi.visible = false; Networking.wifiEnabled = false; } }
    }
    RowLayout {
        Label {
            text: !controls.adapter ? "Bluetooth  ·  No adapter available"
                : "Bluetooth  ·  " + (controls.adapter.enabled ? controls.adapter.name : "Off")
        }
        BarButton {
            visible: !!controls.adapter
            theme: controls.theme
            label: controls.adapter?.enabled ? "Disable Bluetooth" : "Enable Bluetooth"
            onClicked: if (controls.adapter) controls.adapter.enabled = !controls.adapter.enabled
        }
    }
}
