import QtQuick
import QtQuick.Layouts

Rectangle {
    id: banner
    required property var theme
    required property var entry
    signal openRequested()
    signal hideRequested()
    implicitHeight: body.implicitHeight + theme.padding * 2
    color: theme.background
    radius: theme.radius
    border.width: 1
    border.color: theme.accent

    ColumnLayout {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: banner.theme.padding
        spacing: 4

        Text {
            Layout.fillWidth: true
            text: banner.entry?.title ?? ""
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: banner.theme.accent
            font.family: banner.theme.font
            font.pointSize: banner.theme.size
        }

        Text {
            Layout.fillWidth: true
            visible: !!text
            text: banner.entry?.body ?? ""
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: banner.theme.foreground
            font.family: banner.theme.font
            font.pointSize: banner.theme.size
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            BarButton { theme: banner.theme; label: qsTr("Open notifications"); onClicked: banner.openRequested() }
            BarButton { theme: banner.theme; label: qsTr("Hide"); onClicked: banner.hideRequested() }
        }
    }
}
