import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FocusScope {
    id:picker
    required property var theme
    signal chosen(string name)
    signal editRequested()
    property var entries:[]
    property string message:""
    function focusCurrent() {
        const n=entries.findIndex(t=>t.label===theme.id);
        grid.currentIndex=Math.max(0,n); grid.forceActiveFocus();
    }
    Component.onCompleted:worker.running=true
    Process {
        id:worker
        command:[Quickshell.env("HOME")+"/.local/bin/desktop-tool","list","theme"]
        stdout:StdioCollector{id:response}
        onExited:{
            try{const r=JSON.parse(response.text);picker.entries=r.rows??[];picker.message=r.error??"";}catch(e){picker.message="Unable to load themes";}
            Qt.callLater(picker.focusCurrent);
        }
    }
    ColumnLayout {
        anchors.fill:parent;spacing:8
        RowLayout {
            Layout.fillWidth:true
            Text{Layout.fillWidth:true;text:"Themes";color:picker.theme.accent;font.family:picker.theme.font;font.pointSize:picker.theme.size+2}
            BarButton{theme:picker.theme;label:"Edit / add";onClicked:picker.editRequested()}
        }
        GridView {
            id:grid
            Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            cellWidth:Math.max(132,width/Math.max(1,Math.floor(width/184)))
            cellHeight:142
            model:picker.entries
            keyNavigationEnabled:true
            activeFocusOnTab:true
            Keys.onReturnPressed:if(currentIndex>=0&&currentIndex<picker.entries.length)picker.chosen(picker.entries[currentIndex].label)
            Keys.onEnterPressed:if(currentIndex>=0&&currentIndex<picker.entries.length)picker.chosen(picker.entries[currentIndex].label)
            delegate:Rectangle{
                required property var modelData
                required property int index
                width:grid.cellWidth-8;height:grid.cellHeight-8;radius:picker.theme.radius
                color:picker.theme.surface
                border.color:grid.currentIndex===index||modelData.label===picker.theme.id?picker.theme.accent:picker.theme.surface
                border.width:grid.currentIndex===index?2:1
                ColumnLayout{
                    anchors.fill:parent;anchors.margins:5
                    Image{Layout.fillWidth:true;Layout.fillHeight:true;source:"file://"+modelData.wallpaper;fillMode:Image.PreserveAspectCrop;asynchronous:true;sourceSize.width:320;clip:true}
                    RowLayout{
                        Rectangle{width:13;height:13;radius:3;color:modelData.accent}
                        Text{Layout.fillWidth:true;text:modelData.detail;elide:Text.ElideRight;color:picker.theme.foreground;font.family:picker.theme.font;font.pointSize:picker.theme.size}
                    }
                }
                MouseArea{anchors.fill:parent;onClicked:{grid.currentIndex=index;picker.chosen(modelData.label)}}
            }
        }
        Text{visible:!!picker.message;text:picker.message;color:picker.theme.accent}
    }
}
