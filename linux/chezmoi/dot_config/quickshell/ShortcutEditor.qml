import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id:editor
    required property var theme
    property string message:""
    property string loaded:""
    property string operation:""
    property var leaders: []
    readonly property var leaderNames: [{"id":"system_leader","label":"System menus"},{"id":"window_leader","label":"Window commands"},{"id":"window_extra_leader","label":"Extra window commands"},{"id":"navigation_leader","label":"Layouts and overview"},{"id":"workspace_leader","label":"Workspace selection"}]
    function readLeaders() {
        leaders=leaderNames.map(item=>{const match=source.text.split("\n").find(line=>line.startsWith("var="+item.id+","));return {id:item.id,label:item.label,value:match?match.slice(("var="+item.id+",").length):""};});
    }
    function draftLeader(name,value) {
        const tokens=value.trim().toUpperCase().split("+").map(s=>s.trim());
        if(!tokens.length||tokens.some(t=>!["SUPER","CTRL","ALT","SHIFT","NONE"].includes(t))||new Set(tokens).size!==tokens.length||(tokens.includes("NONE")&&tokens.length!==1)){message="Use Super, Ctrl, Alt, Shift or a combination; NONE alone is allowed.";return;}
        const prefix="var="+name+",";
        const lines=source.text.split("\n");const index=lines.findIndex(line=>line.startsWith(prefix));
        if(index<0){message="Leader definition missing in the draft.";return;}
        lines[index]=prefix+tokens.join("+");source.text=lines.join("\n");readLeaders();message="Draft updated. Validate & save to apply.";
    }
    function request(kind,args) {
        if(worker.running)return;
        operation=kind;
        worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind].concat(args??[]);
        worker.running=true;
    }
    Component.onCompleted:request("shortcuts-load")
    Process {
        id:worker
        stdout:StdioCollector{id:output}
        onExited:{
            try {
                const r=JSON.parse(output.text);
                if(r.error){editor.message=r.error;return;}
                if(editor.operation==="shortcuts-load"){editor.loaded=r.message;source.text=r.message;editor.readLeaders();}
                else if(editor.operation==="shortcuts-save"){editor.loaded=source.text;}
                editor.message=editor.operation==="shortcuts-load"?"":r.message;
            }catch(error){editor.message=String(error);}
        }
    }
    component Label:Text {
        Layout.fillWidth:true; wrapMode:Text.Wrap; color:editor.theme.foreground; font.family:editor.theme.font; font.pointSize:editor.theme.size
    }
    Label { text:"Mango keybindings · authoritative source"; color:editor.theme.accent; font.bold:true }
    Label { text:"Add a direct binding to the draft or edit existing bindings. New conflicts and parser errors are rejected. Existing keymap is unchanged until Save." }
    Label { text:"Modifier groups · change an entire group without editing every binding."; color:editor.theme.accent; font.bold:true }
    Repeater {
        model:editor.leaders
        RowLayout {
            required property var modelData
            Label { text:modelData.label }
            C.TextField { id:leaderValue; Layout.preferredWidth:160; text:modelData.value; placeholderText:"SUPER+CTRL"; onAccepted:editor.draftLeader(modelData.id,text) }
            BarButton {theme:editor.theme; label:"Set draft"; onClicked:editor.draftLeader(modelData.id,leaderValue.text)}
        }
    }
    Label { text:"The existing defaults are preserved. Conflicting expanded key combinations are rejected on Save. Tap Super is independent." }
    RowLayout {
        C.TextField { id:mods; Layout.fillWidth:true; placeholderText:"ALT+SHIFT" }
        C.TextField { id:key; Layout.fillWidth:true; placeholderText:"Key" }
        C.TextField { id:dispatch; Layout.fillWidth:true; placeholderText:"Action,argument" }
        BarButton {
            theme:editor.theme; label:"Add"
            enabled:!!key.text.trim()&&!!dispatch.text.trim()
            onClicked:{
                if(/[\r\n,]/.test(mods.text)||/[\r\n,]/.test(key.text)||/[\r\n]/.test(dispatch.text)){editor.message="Invalid binding";return;}
                source.text+="\nbind="+(mods.text.trim()||"NONE")+","+key.text.trim()+","+dispatch.text.trim()+"\n";
            }
        }
    }
    C.ScrollView {
        Layout.fillWidth:true; Layout.preferredHeight:300
        C.TextArea {
            id:source; color:editor.theme.foreground; font.family:"monospace"; font.pointSize:editor.theme.size
            selectByMouse:true; wrapMode:TextEdit.NoWrap
            background:Rectangle{color:editor.theme.surface;radius:editor.theme.radius}
        }
    }
    RowLayout {
        BarButton {theme:editor.theme; label:"Reset draft"; onClicked:{source.text=editor.loaded;editor.readLeaders();}}
        BarButton {theme:editor.theme; label:"Reload"; enabled:!worker.running;onClicked:editor.request("shortcuts-load")}
        Item {Layout.fillWidth:true}
        BarButton {theme:editor.theme;label:"Validate & save";selected:true;enabled:!worker.running&&source.text!==editor.loaded;onClicked:editor.request("shortcuts-save",[source.text])}
    }
    Label { text:editor.message; visible:!!text; color:editor.theme.accent }
}
