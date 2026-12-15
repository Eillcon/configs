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
                if(editor.operation==="shortcuts-load"){editor.loaded=r.message;source.text=r.message;}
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
        BarButton {theme:editor.theme; label:"Reset draft"; onClicked:source.text=editor.loaded}
        BarButton {theme:editor.theme; label:"Reload"; enabled:!worker.running;onClicked:editor.request("shortcuts-load")}
        Item {Layout.fillWidth:true}
        BarButton {theme:editor.theme;label:"Validate & save";selected:true;enabled:!worker.running&&source.text!==editor.loaded;onClicked:editor.request("shortcuts-save",[source.text])}
    }
    Label { text:editor.message; visible:!!text; color:editor.theme.accent }
}
