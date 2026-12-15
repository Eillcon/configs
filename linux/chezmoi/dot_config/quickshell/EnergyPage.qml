import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id:page
    required property var theme
    property var devices:[]
    property string message:""
    function request(kind,args){
        if(worker.running)return
        worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind].concat(args??[])
        worker.running=true
    }
    Component.onCompleted:request("brightness-list")
    Process {
        id:worker
        stdout:StdioCollector{id:response}
        onExited:{
            try{const r=JSON.parse(response.text);if(r.error){page.message=r.error;return;}page.devices=JSON.parse(r.message);page.message=page.devices.length?"":"No supported laptop backlights."}
            catch(e){page.message=String(e)}
        }
    }
    Text {Layout.fillWidth:true;text:"Backlight control";color:page.theme.foreground;font.family:page.theme.font;font.pointSize:page.theme.size+2}
    Repeater {
        model:page.devices
        RowLayout {
            required property var modelData
            Layout.fillWidth:true
            Text{Layout.fillWidth:true;text:modelData.name;color:page.theme.foreground;font.family:page.theme.font}
            C.Slider{id:level;from:5;to:100;stepSize:1;value:modelData.percent;Layout.fillWidth:true}
            Text{text:Math.round(level.value)+"%";color:page.theme.muted}
            BarButton{theme:page.theme;label:"Apply";enabled:!worker.running;onClicked:page.request("brightness-set",[modelData.name,String(Math.round(level.value))])}
        }
    }
    Text{Layout.fillWidth:true;text:page.message;visible:!!text;wrapMode:Text.Wrap;color:page.theme.muted}
    BarButton{theme:page.theme;label:"Refresh";enabled:!worker.running;onClicked:page.request("brightness-list")}
    Text{Layout.fillWidth:true;text:"Optional brightnessctl backend; external desktop monitors may require a separate supported DDC interface. Suspend remains gated in preferences.";wrapMode:Text.Wrap;color:page.theme.muted;font.family:page.theme.font}
    Item{Layout.fillHeight:true}
}
