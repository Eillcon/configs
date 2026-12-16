import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io
import "LayoutModes.js" as Modes

FocusScope {
    id: selector
    required property var theme
    required property var configuredOrder
    signal dismissed()
    property var draft: Modes.order(configuredOrder)
    property bool editing: false
    property string message: ""
    property string operation: ""
    readonly property var definitions: Modes.definitions()
    readonly property var shown: draft.map(id=>definitions.find(d=>d.id===id))
    function focusFirst() { forceActiveFocus(); }
    function choose(index) {
        if(editing||worker.running||index<0||index>=draft.length)return;
        request("layout",[draft[index]]);
    }
    function request(kind,args) {
        if(worker.running)return;
        operation=kind;
        worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind].concat(args);
        worker.running=true;
    }
    Keys.onPressed: event=>{
        if(event.key>=Qt.Key_1&&event.key<=Qt.Key_9&&!editing){
            choose(event.key-Qt.Key_1);event.accepted=true;
        }
    }
    Component.onCompleted: focusFirst()
    Process {
        id:worker
        stdout:StdioCollector {id:response}
        onExited:{
            try {
                const result=JSON.parse(response.text);
                if(result.error){selector.message=result.error;return;}
                if(selector.operation==="layout")selector.dismissed();
                else {selector.editing=false;selector.message="Layout order saved.";selector.focusFirst();}
            } catch(error) {selector.message=String(error);}
        }
    }
    ColumnLayout {
        anchors.fill:parent
        spacing:8
        Text {Layout.fillWidth:true;text:selector.editing?"Reorder or hide layouts; save to keep your changes.":"Press a number or click a layout. Applies to the current workspace.";wrapMode:Text.Wrap;color:selector.theme.muted;font.family:selector.theme.font;font.pointSize:selector.theme.size}
        C.ScrollView {
            Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            contentWidth:availableWidth
            GridLayout {
                width:parent.width
                columns:selector.width>=560?4:2
                rowSpacing:6;columnSpacing:6
                Repeater {
                    model:selector.shown
                    ColumnLayout {
                        id:tile
                        required property var modelData
                        required property int index
                        Layout.fillWidth:true
                        spacing:2
                        Rectangle {
                            Layout.fillWidth:true;Layout.preferredHeight:92
                            radius:selector.theme.radius
                            color:selector.theme.surface
                            border.color:selector.theme.muted
                            border.width:1
                            Text {anchors.top:parent.top;anchors.left:parent.left;anchors.margins:5;text:tile.index+1;color:selector.theme.accent;font.family:selector.theme.font}
                            Item {
                                id:preview
                                anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:caption.top
                                anchors.leftMargin:22;anchors.rightMargin:12;anchors.topMargin:12;anchors.bottomMargin:5
                                Repeater {
                                    model:tile.modelData.rects
                                    Rectangle {
                                        required property var modelData
                                        x:modelData[0]*preview.width;y:modelData[1]*preview.height
                                        width:modelData[2]*preview.width;height:modelData[3]*preview.height
                                        color:selector.theme.background;border.color:selector.theme.accent;border.width:1;radius:2
                                    }
                                }
                            }
                            Text {id:caption;anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter;anchors.bottomMargin:5;text:tile.modelData.name;color:selector.theme.foreground;font.family:selector.theme.font;font.pointSize:selector.theme.size}
                            TapHandler {enabled:!selector.editing&&!worker.running;onTapped:selector.choose(tile.index)}
                            Accessible.role:Accessible.Button
                            Accessible.name:(tile.index+1)+". "+tile.modelData.name
                            Accessible.onPressAction:selector.choose(tile.index)
                            activeFocusOnTab:!selector.editing
                            Keys.onReturnPressed:selector.choose(tile.index)
                            Keys.onSpacePressed:selector.choose(tile.index)
                        }
                        RowLayout {
                            visible:selector.editing
                            BarButton {theme:selector.theme;label:"←";enabled:tile.index>0;onClicked:selector.draft=Modes.move(selector.draft,tile.index,-1)}
                            BarButton {theme:selector.theme;label:"→";enabled:tile.index<selector.draft.length-1;onClicked:selector.draft=Modes.move(selector.draft,tile.index,1)}
                            BarButton {theme:selector.theme;label:"Hide";enabled:selector.draft.length>1;onClicked:selector.draft=selector.draft.filter(id=>id!==tile.modelData.id)}
                        }
                    }
                }
            }
        }
        Flow {
            Layout.fillWidth:true;visible:selector.editing;spacing:4
            Repeater {
                model:selector.definitions.filter(d=>!selector.draft.includes(d.id))
                BarButton {required property var modelData;theme:selector.theme;label:"Add "+modelData.name;onClicked:selector.draft=selector.draft.concat([modelData.id])}
            }
        }
        Text {Layout.fillWidth:true;visible:!!selector.message;text:selector.message;wrapMode:Text.Wrap;color:selector.theme.accent;font.family:selector.theme.font}
        RowLayout {
            Layout.fillWidth:true
            BarButton {theme:selector.theme;label:selector.editing?"Cancel":"Reorder";enabled:!worker.running;onClicked:{if(selector.editing)selector.draft=Modes.order(selector.configuredOrder);selector.editing=!selector.editing;selector.message="";selector.focusFirst()}}
            Item {Layout.fillWidth:true}
            BarButton {theme:selector.theme;label:"Save order";visible:selector.editing;enabled:!worker.running;onClicked:selector.request("layout-order-save",[JSON.stringify(selector.draft)])}
        }
    }
}
