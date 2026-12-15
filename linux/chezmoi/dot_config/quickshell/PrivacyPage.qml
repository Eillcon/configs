import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id:page
    required property var theme
    required property var captures
    spacing:8
    Text {Layout.fillWidth:true;text:page.captures.length?"Active PipeWire capture links":"No active PipeWire capture links detected";color:page.theme.foreground;font.family:page.theme.font;font.pointSize:page.theme.size+1;wrapMode:Text.Wrap}
    Flickable {
        Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:width;contentHeight:records.implicitHeight
        ColumnLayout {
            id:records;width:parent.width
            Repeater {
                model:page.captures
                Rectangle {
                    required property var modelData
                    Layout.fillWidth:true;implicitHeight:58;color:page.theme.surface;radius:8
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:8
                        Text {Layout.fillWidth:true;text:modelData.kind+" · "+modelData.app;elide:Text.ElideRight;color:page.theme.accent;font.family:page.theme.font}
                        Text {Layout.fillWidth:true;text:modelData.source;elide:Text.ElideRight;color:page.theme.muted;font.family:page.theme.font}
                    }
                }
            }
        }
    }
    Text {Layout.fillWidth:true;text:"PipeWire-visible capture only. Direct device access and camera versus screen classification are not guaranteed.";wrapMode:Text.Wrap;color:page.theme.muted;font.family:page.theme.font;font.pointSize:page.theme.size}
}
