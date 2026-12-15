import QtQuick
import QtQuick.Layouts

RowLayout {
    id: indicators
    required property var theme
    required property var system
    property bool compact: false
    signal requested(string section)
    spacing: 2
    // Keep unavailable states distinct from radios that are off or disconnected.
    readonly property var networkLabels: ({
        wifi: [qsTr("Wi-Fi"), qsTr("Wi-Fi connected")],
        wired: [qsTr("LAN"), qsTr("Ethernet connected")],
        off: [qsTr("Wi-Fi off"), qsTr("Wi-Fi disabled")],
        disconnected: [qsTr("Net idle"), qsTr("Network disconnected")],
        unavailable: [qsTr("Net —"), qsTr("Network unavailable")]
    })
    readonly property var bluetoothLabels: ({
        connected: [qsTr("BT"), qsTr("Bluetooth connected")],
        disconnected: [qsTr("BT idle"), qsTr("Bluetooth disconnected")],
        off: [qsTr("BT off"), qsTr("Bluetooth disabled")],
        unavailable: [qsTr("BT —"), qsTr("Bluetooth unavailable")]
    })

    BarButton {
        objectName: "panelNetwork"
        visible: !indicators.compact
        theme: indicators.theme
        label: indicators.networkLabels[indicators.system.networkStatus][0]
        Accessible.name: indicators.networkLabels[indicators.system.networkStatus][1]
        occupied: indicators.system.networkStatus === "wifi" || indicators.system.networkStatus === "wired"
        onClicked: indicators.requested("network")
    }
    BarButton {
        objectName: "panelBluetooth"
        visible: !indicators.compact
        theme: indicators.theme
        label: indicators.bluetoothLabels[indicators.system.bluetoothStatus][0]
        Accessible.name: indicators.bluetoothLabels[indicators.system.bluetoothStatus][1]
        occupied: indicators.system.bluetoothStatus === "connected"
        onClicked: indicators.requested("bluetooth")
    }
    BarButton {
        id: volume
        objectName: "panelVolume"
        theme: indicators.theme
        readonly property var audio: indicators.system.audio
        readonly property int percent: Math.round((audio?.volume ?? 0) * 100)
        label: !audio ? qsTr("Vol —") : audio.muted ? qsTr("Muted") : qsTr("%1%").arg(percent)
        Accessible.name: !audio ? qsTr("System controls, audio unavailable") : audio.muted
            ? qsTr("System controls, output muted") : qsTr("System controls, %1 percent volume").arg(percent)
        onClicked: indicators.requested("audio")

        Rectangle {
            id: meter
            visible: !!volume.audio
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            height: 2
            radius: 1
            color: indicators.theme.muted
            opacity: .65
        }
        Rectangle {
            anchors.left: meter.left
            anchors.bottom: meter.bottom
            height: meter.height
            width: meter.width * Math.min(1, Math.max(0, volume.audio?.volume ?? 0))
            visible: meter.visible && !volume.audio?.muted
            radius: meter.radius
            color: indicators.theme.accent
        }
        WheelHandler {
            onWheel: event => {
                if (!volume.audio || !event.angleDelta.y) return;
                indicators.system.shiftVolume(Math.sign(event.angleDelta.y) * 0.05);
            }
        }
    }
}
