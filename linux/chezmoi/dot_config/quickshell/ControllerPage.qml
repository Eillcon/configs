import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var theme
    required property var controller
    required property var settings
    spacing:8
    Text { Layout.fillWidth:true; text:page.controller.selected?.name??"No accessible joystick device"; color:page.theme.accent; font.family:page.theme.font; font.pointSize:page.theme.size+1 }
    Flow {
        Layout.fillWidth:true; spacing:4
        Repeater {
            model:page.controller.devices
            BarButton { required property var modelData; theme:page.theme; label:modelData.name; selected:modelData.path===page.controller.selected?.path; onClicked:page.controller.selectedPath=modelData.path }
        }
    }
    ControllerView {
        Layout.alignment:Qt.AlignHCenter
        Layout.preferredWidth:300; Layout.preferredHeight:170
        visible:!!page.controller.selected
        theme:page.theme; snapshot:page.controller.selected; settings:page.settings
    }
    Text { Layout.fillWidth:true; visible:page.controller.denied.length>0; text:page.controller.denied.join("\n"); wrapMode:Text.Wrap; color:page.theme.muted; font.family:page.theme.font }
    Text { Layout.fillWidth:true; visible:!!page.controller.selected; text:"Buttons: "+Object.keys(page.controller.selected?.buttons??{}).filter(k=>page.controller.selected.buttons[k]).join(", "); color:page.theme.foreground; font.family:page.theme.font }
    Text { Layout.fillWidth:true; visible:!!page.controller.selected; text:"Axes: "+Object.entries(page.controller.selected?.axes??{}).map(([k,v])=>k+": "+v.toFixed(2)).join("   "); wrapMode:Text.Wrap; color:page.theme.foreground; font.family:page.theme.font }
    Text { Layout.fillWidth:true; text:"Outline mapping is configurable in desktop.json. No controller remapping, input grab or elevated permissions."; wrapMode:Text.Wrap; color:page.theme.muted; font.family:page.theme.font; font.pointSize:page.theme.size }
}
