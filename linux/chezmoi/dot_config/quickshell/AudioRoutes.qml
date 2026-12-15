import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id:page
    required property var theme
    property var routes:({})
    property string message:""
    property string operation:""
    function request(kind,args) {
        if(worker.running)return;
        operation=kind;
        worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind].concat(args??[]);
        worker.running=true;
    }
    Component.onCompleted:request("audio-routes")
    Process {
        id:worker
        stdout:StdioCollector{id:response}
        onExited:{
            try {
                const data=JSON.parse(response.text);
                if(data.error){page.message=data.error;return;}
                if(page.operation==="audio-routes")page.routes=JSON.parse(data.message);
                else {page.message=data.message;Qt.callLater(()=>page.request("audio-routes"));}
            }catch(e){page.message=String(e)}
        }
    }
    RowLayout {
        Text {Layout.fillWidth:true;text:"Per-application routing";color:page.theme.accent;font.family:page.theme.font;font.pointSize:page.theme.size+2}
        BarButton {theme:page.theme;label:"Refresh";enabled:!worker.running;onClicked:page.request("audio-routes")}
    }
    Repeater {
        model:["playback","capture"]
        ColumnLayout {
            required property string modelData
            id:group
            Layout.fillWidth:true
            Text {text:group.modelData==="playback"?"Playback destinations":"Capture sources";color:page.theme.foreground;font.family:page.theme.font}
            Repeater {
                model:page.routes[group.modelData]??[]
                RowLayout {
                    required property var modelData
                    id:stream
                    Layout.fillWidth:true
                    Text {Layout.fillWidth:true;text:stream.modelData.name;elide:Text.ElideRight;color:page.theme.foreground;font.family:page.theme.font}
                    C.ComboBox {
                        id:destination
                        Layout.preferredWidth:190
                        model:page.routes[group.modelData==="playback"?"sinks":"sources"]??[]
                        textRole:"name";valueRole:"id"
                        currentIndex:model.findIndex(d=>d.id===stream.modelData.target)
                    }
                    BarButton {theme:page.theme;label:"Route";enabled:!worker.running&&destination.currentIndex>=0;onClicked:page.request("audio-route",[group.modelData,String(stream.modelData.id),String(destination.currentValue)])}
                }
            }
        }
    }
    Text {Layout.fillWidth:true;text:page.message;visible:!!text;wrapMode:Text.Wrap;color:page.theme.muted;font.family:page.theme.font}
}
