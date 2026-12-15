import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: state
    property bool enabled: false
    property var devices: []
    property var denied: []
    readonly property var dualsense: devices.find(d=>/dualsense|wireless controller/i.test(d.name)) ?? null
    property string selectedPath: ""
    readonly property var selected: devices.find(d=>d.path===selectedPath) ?? dualsense ?? devices[0] ?? null
    onEnabledChanged: { stream.running=enabled; if(!enabled) {devices=[];denied=[];} }
    Process {
        id: stream
        command:[Quickshell.env("HOME")+"/.local/bin/controller-stream"]
        stdout:SplitParser {
            onRead:data=>{
                try { const value=JSON.parse(data); state.devices=value.devices??[]; state.denied=value.denied??[]; }
                catch(error) { console.warn("Controller: "+error); }
            }
        }
        onExited: { state.devices=[]; if(state.enabled) retry.start(); }
    }
    Timer { id:retry; interval:3000; onTriggered: if(state.enabled) stream.running=true }
}
