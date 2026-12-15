import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id:page
    required property var theme
    required property string gameId
    signal closeRequested()
    property string message:""
    property string operation:""
    property var game:({})
    function request(kind,args){if(worker.running)return;operation=kind;worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind,gameId].concat(args??[]);worker.running=true}
    Component.onCompleted:request("game-settings")
    Process {
        id:worker
        stdout:StdioCollector{id:response}
        onExited:{
            try {
                const r=JSON.parse(response.text);if(r.error){page.message=r.error;return}
                if(page.operation==="game-settings"){
                    const g=JSON.parse(r.message);page.game=g;extra.text=JSON.stringify(g.extraArgs??[]);env.text=JSON.stringify(g.environment??{},null,2);
                    mode.checked=g.gamemode===true;hud.checked=g.mangohud===true;presets.currentIndex=Math.max(0,presets.model.indexOf(g.overlayPreset??"minimal"));fps.value=g.fpsLimit??0
                }else page.message=r.message
            }catch(e){page.message=String(e)}
        }
    }
    Text {Layout.fillWidth:true;text:page.game.name??"Game configuration";color:page.theme.accent;font.family:page.theme.font;font.pointSize:page.theme.size+3}
    RowLayout {C.CheckBox{id:mode;text:"GameMode"} C.CheckBox{id:hud;text:"MangoHud"} C.ComboBox{id:presets;model:["minimal","detailed","benchmark","custom"]} C.SpinBox{id:fps;from:0;to:500;value:0}}
    Text {Layout.fillWidth:true;text:"FPS limit: 0 disables; 15–500 supported. Launch-time options only.";wrapMode:Text.Wrap;color:page.theme.muted;font.family:page.theme.font}
    C.TextField{id:extra;Layout.fillWidth:true;placeholderText:"Additional arguments (JSON array)"}
    C.TextArea{id:env;Layout.fillWidth:true;Layout.preferredHeight:90;placeholderText:"Environment overrides (JSON object)";color:page.theme.foreground;background:Rectangle{color:page.theme.surface;radius:8}}
    RowLayout {
        BarButton{theme:page.theme;label:"Back";onClicked:page.closeRequested()}
        Item{Layout.fillWidth:true}
        BarButton {
            theme:page.theme;label:"Save game configuration";selected:true;enabled:!worker.running
            onClicked:{
                try {page.request("game-settings-save",[JSON.stringify({extraArgs:JSON.parse(extra.text),environment:JSON.parse(env.text),gamemode:mode.checked,mangohud:hud.checked,overlayPreset:presets.currentText,fpsLimit:fps.value})])}
                catch(e){page.message=String(e)}
            }
        }
    }
    Text {Layout.fillWidth:true;visible:!!page.message;text:page.message;wrapMode:Text.Wrap;color:page.theme.muted;font.family:page.theme.font}
}
