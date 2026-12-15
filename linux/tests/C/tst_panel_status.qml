import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop

Item {
    width: 460
    height: 300
    readonly property var theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
        foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2 })

    QtObject {
        id: backend
        property string networkStatus: "wired"
        property string bluetoothStatus: "unavailable"
        property var audio: sound
        property var output: ({ description: "Test output" })
        property var input: ({ description: "Test mic" })
        property var extraOutput: ({ description: "USB output" })
        property var selectedDevice: null
        property bool selectedOutput: false
        property int wifiWrites: 0
        property var microphone: mic
        property bool ethernetConnected: networkStatus === "wired"
        property var wifi: null
        property bool wifiEnabled: false
        property bool wifiHardwareEnabled: false
        property var adapter: null
        property var bluetoothDevices: []
        property real lastShift: 0
        function shiftVolume(delta) { lastShift = delta; sound.volume += delta; }
        function toggleMute() { sound.muted = !sound.muted; }
        function toggleMicrophone() { mic.muted = !mic.muted; }
        function audioDevices(sinks) { return sinks ? [output, extraOutput] : [input]; }
        function setAudioDevice(device, sink) { selectedDevice = device; selectedOutput = sink; }
        function setWifi(enabled) { wifiWrites++; wifiEnabled = enabled; }
    }

    QtObject {
        id: savedNetwork
        property string name: "Saved Wi-Fi"
        property bool known: true
        property bool connected: false
        property bool stateChanging: false
        property int requests: 0
        function connect() { requests++; }
    }
    QtObject {
        id: pairedDevice
        property string name: "Paired speakers"
        property bool paired: true
        property bool connected: false
        property bool blocked: false
        property int requests: 0
        function connect() { requests++; }
    }
    QtObject { id: sound; property real volume: 0.5; property bool muted: false }
    QtObject { id: mic; property bool muted: false }

    Desktop.PanelStatus {
        id: status
        theme: parent.theme
        system: backend
    }
    Desktop.SystemControls {
        id: controls
        y: 32
        width: parent.width
        height: parent.height - y
        theme: parent.theme
        system: backend
        displayComponent: Component { Item { objectName: "mockDisplayPage"; implicitHeight: 420 } }
        onSectionRequested: next => section = next
    }
    SignalSpy { id: requested; target: status; signalName: "requested" }

    TestCase {
        name: "PanelStatus"
        when: windowShown
        function init() {
            status.compact = false;
            backend.networkStatus = "wired";
            backend.bluetoothStatus = "unavailable";
            backend.audio = sound;
            sound.volume = .5;
            sound.muted = false;
            backend.selectedDevice = null;
            backend.selectedOutput = false;
            backend.wifi = null;
            backend.wifiEnabled = false;
            backend.wifiHardwareEnabled = false;
            backend.wifiWrites = 0;
            backend.adapter = null;
            backend.bluetoothDevices = [];
            savedNetwork.requests = 0;
            pairedDevice.requests = 0;
            requested.clear();
            controls.section = "audio";
        }

        function test_indicators_and_compact() {
            const network = findChild(status, "panelNetwork");
            const bluetooth = findChild(status, "panelBluetooth");
            const volume = findChild(status, "panelVolume");
            compare(network.label, "LAN");
            compare(bluetooth.label, "BT —");
            backend.networkStatus = "off";
            backend.bluetoothStatus = "disconnected";
            compare(network.label, "Wi-Fi off");
            compare(bluetooth.label, "BT idle");
            status.compact = true;
            verify(!network.visible && !bluetooth.visible);
            tryVerify(() => volume.visible && status.implicitWidth < 100);
        }

        function test_keyboard_and_wheel() {
            const network = findChild(status, "panelNetwork");
            const volume = findChild(status, "panelVolume");
            network.forceActiveFocus();
            keyClick(Qt.Key_Return);
            compare(requested.signalArguments[0][0], "network");
            mouseWheel(volume, volume.width / 2, volume.height / 2, 0, 120);
            compare(backend.lastShift, .05);
            compare(volume.label, "55%");
            sound.muted = true;
            compare(volume.label, "Muted");
            backend.audio = null;
            compare(volume.label, "Vol —");
            volume.forceActiveFocus();
            keyClick(Qt.Key_Space);
            compare(requested.signalArguments[1][0], "audio");
        }

        function findButton(parent, label) {
            if (parent.visible && parent.label === label) return parent;
            for (const child of parent.children) {
                const found = findButton(child, label);
                if (found) return found;
            }
            return null;
        }

        function activate(label) {
            tryVerify(() => findButton(controls, label) !== null);
            findButton(controls, label).forceActiveFocus();
            keyClick(Qt.Key_Return);
        }

        function test_device_actions() {
            activate("USB output");
            compare(backend.selectedDevice, backend.extraOutput);
            verify(backend.selectedOutput);
            activate("Mute mic");
            verify(mic.muted);
            backend.wifi = { connected: true, networks: { values: [savedNetwork] } };
            backend.wifiEnabled = true;
            backend.wifiHardwareEnabled = true;
            controls.section = "network";
            activate("Saved Wi-Fi");
            compare(savedNetwork.requests, 0);
            activate("Confirm");
            compare(savedNetwork.requests, 1);
            activate("Disable Wi-Fi");
            compare(backend.wifiWrites, 0);
            activate("Cancel");
            verify(backend.wifiEnabled);
            backend.adapter = { enabled: true };
            backend.bluetoothDevices = [pairedDevice];
            controls.section = "bluetooth";
            activate("Connect");
            compare(pairedDevice.requests, 1);
        }

        function test_display_component_is_lazy() {
            verify(findChild(controls, "mockDisplayPage") === null);
            controls.section = "display";
            tryVerify(() => findChild(controls, "mockDisplayPage") !== null);
            controls.focusSection();
            compare(controls.Window.window.activeFocusItem.label, "Display");
            controls.section = "audio";
            tryVerify(() => findChild(controls, "mockDisplayPage") === null);
        }

        function test_no_redundant_menu_actions() {
            for (const label of ["Themes","Power","Notifications","Tools","Close"])
                verify(findButton(controls,label) === null);
        }

        function test_controls_sections() {
            controls.focusSection();
            compare(controls.Window.window.activeFocusItem.label, "Audio");
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Return);
            compare(controls.section, "network");
            controls.section = "bluetooth";
            controls.focusSection();
            compare(controls.Window.window.activeFocusItem.label, "Bluetooth");
        }
    }
}
