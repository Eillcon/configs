import QtQuick
import QtQuick.Layouts

ListView {
    id: list
    required property var theme
    required property var history
    clip: true
    spacing: 4
    model: history.entries
    Text {
        anchors.centerIn: parent
        visible: !list.count
        text: "No notifications"
        color: list.theme.muted
        font.family: list.theme.font
        font.pointSize: list.theme.size
    }
    delegate: Rectangle {
        id: card
        required property var modelData
        width: list.width
        height: content.implicitHeight + 12
        radius: list.theme.radius
        color: list.theme.surface
        ColumnLayout {
            id: content
            x: 8
            y: 6
            width: parent.width - 16
            spacing: 3
            RowLayout {
                Text {
                    Layout.fillWidth: true
                    text: card.modelData.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: list.theme.accent
                    font.family: list.theme.font
                    font.pointSize: list.theme.size
                }
                BarButton { theme: list.theme; label: "Dismiss"; onClicked: list.history.remove(card.modelData) }
            }
            Text {
                Layout.fillWidth: true
                visible: !!text
                text: card.modelData.body
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: list.theme.foreground
                font.family: list.theme.font
                font.pointSize: list.theme.size
            }
            Flow {
                Layout.fillWidth: true
                visible: actions.count > 0
                spacing: 4
                Repeater {
                    id: actions
                    model: card.modelData.live?.actions ?? []
                    delegate: BarButton {
                        required property var modelData
                        theme: list.theme
                        label: modelData.text || "Open"
                        onClicked: modelData.invoke()
                    }
                }
            }
        }
    }
}
