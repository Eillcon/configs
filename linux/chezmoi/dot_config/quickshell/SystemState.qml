import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

Scope {
    id: state
    property var preferences:({})
    readonly property real volumeLimit:Math.max(0,Math.min(1,Number(preferences.deviceLimits?.[output?.name]??preferences.volumeLimit??1)))
    function setVolume(value){if(audio)audio.volume=Math.max(0,Math.min(volumeLimit,value));}
    readonly property var output: Pipewire.defaultAudioSink
    readonly property var input: Pipewire.defaultAudioSource
    readonly property var audio: output?.ready ? output.audio : null
    readonly property var microphone: input?.ready ? input.audio : null
    readonly property var networkDevices: Array.from(Networking.devices.values)
    readonly property var wifi: networkDevices.find(device => device.type === DeviceType.Wifi && device.connected)
        ?? networkDevices.find(device => device.type === DeviceType.Wifi)
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled
    readonly property bool ethernetConnected: networkDevices.some(device => device.type === DeviceType.Wired && device.connected)
    readonly property string networkStatus: Networking.backend === NetworkBackendType.None ? "unavailable"
        : wifi?.connected ? "wifi" : ethernetConnected ? "wired"
        : wifi && (!wifiEnabled || !wifiHardwareEnabled) ? "off" : "disconnected"
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var bluetoothDevices: Array.from(adapter?.devices.values ?? [])
    readonly property string bluetoothStatus: !adapter ? "unavailable" : !adapter.enabled ? "off"
        : bluetoothDevices.some(device => device.connected) ? "connected" : "disconnected"

    PwObjectTracker {
        objects: [state.output, state.input].filter(node => node !== null && node !== undefined)
    }

    function shiftVolume(delta) {
        if (audio) setVolume(audio.volume + delta);
    }

    function toggleMute() {
        if (audio) audio.muted = !audio.muted;
    }

    function toggleMicrophone() {
        if (microphone) microphone.muted = !microphone.muted;
    }

    function audioDevices(sinks) {
        const type = sinks ? PwNodeType.Sink : PwNodeType.Source;
        return Array.from(Pipewire.nodes.values).filter(node => !node.isStream
            && (node.type & PwNodeType.Audio) && (node.type & type));
    }

    function setAudioDevice(node, outputDevice) {
        if (outputDevice) Pipewire.preferredDefaultAudioSink = node;
        else Pipewire.preferredDefaultAudioSource = node;
    }

    function setWifi(enabled) {
        if (wifi && wifiHardwareEnabled) Networking.wifiEnabled = enabled;
    }

    function setBluetooth(enabled) {
        if (adapter) adapter.enabled = enabled;
    }
}
