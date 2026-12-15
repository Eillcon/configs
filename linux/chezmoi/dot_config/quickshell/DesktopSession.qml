import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: state
    property var ranks: ({})
    property string baseProfile: "General"
    property bool ready: false
    property bool armed: false
    property bool loading: false
    property bool dirty: false
    readonly property string helper: Quickshell.env("HOME")+"/.local/bin/desktop-tool"
    function changed() {
        if (loading || !armed) return;
        dirty=true;
        if (ready) debounce.restart();
    }
    onRanksChanged: changed()
    onBaseProfileChanged: changed()
    Component.onCompleted: {armed=true;reader.running=true}
    Process {
        id:reader
        command:[state.helper,"action","session","load"]
        stdout:StdioCollector {id:output}
        onExited:{
            try {
                const obj=JSON.parse(JSON.parse(output.text).message);
                if (!state.dirty) {
                    state.loading=true;
                    state.ranks=obj.ranks??({});
                    state.baseProfile=obj.baseProfile??"General";
                    state.loading=false;
                }
            } catch(e) {console.warn("Session state could not be loaded");}
            state.ready=true;
            if(state.dirty) debounce.restart();
        }
    }
    Timer {
        id:debounce; interval:750
        onTriggered:{
            if(writer.running){restart();return;}
            writer.payload=JSON.stringify({ranks:state.ranks,baseProfile:state.baseProfile});
            state.dirty=false;writer.running=true;
        }
    }
    Process {
        id:writer
        property string payload:""
        command:[state.helper,"action","session","save"]
        stdinEnabled:true
        onStarted:write(payload+"\n")
        onExited:(code,status)=>{if(code!==0)console.warn("Session state save failed");if(state.dirty)debounce.restart();}
    }
}
