import QtQuick
import QtQuick.Layouts

Rectangle {
    id: card
    required property var theme
    required property var entry
    property bool banner: false
    property bool selected: false
    readonly property var actions: entry?.live?.actions ?? []
    signal openRequested()
    signal dismissRequested()
    signal actionRequested(var action)
    signal moveRequested(int delta)
    implicitHeight: content.implicitHeight + theme.padding * 2
    color: banner ? theme.background : theme.surface
    radius: theme.radius
    border.width: banner || selected ? 1 : 0
    border.color: theme.accent

    function focusActions() {
        if (actionButtons.count) actionButtons.itemAt(0)?.forceActiveFocus();
        else dismissButton.forceActiveFocus();
    }

    function focusAction(index) {
        const count = actionButtons.count + (banner ? 2 : 1);
        const target = (index + count) % count;
        if (target < actionButtons.count) actionButtons.itemAt(target)?.forceActiveFocus();
        else if (banner && target === actionButtons.count) openButton.forceActiveFocus();
        else dismissButton.forceActiveFocus();
    }

    Keys.onUpPressed: moveRequested(-1)
    Keys.onDownPressed: moveRequested(1)

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: card.theme.padding
        spacing: 4

        Text {
            Layout.fillWidth: true
            text: card.entry?.title ?? ""
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: card.theme.accent
            font.family: card.theme.font
            font.pointSize: card.theme.size
        }

        Text {
            Layout.fillWidth: true
            visible: !!text
            text: card.entry?.body ?? ""
            wrapMode: Text.Wrap
            maximumLineCount: card.banner ? 3 : 2147483647
            elide: card.banner ? Text.ElideRight : Text.ElideNone
            textFormat: Text.PlainText
            color: card.theme.foreground
            font.family: card.theme.font
            font.pointSize: card.theme.size
        }

        Flow {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                id: actionButtons
                model: card.banner ? Array.from(card.actions).slice(0, 2) : card.actions
                BarButton {
                    required property int index
                    required property var modelData
                    theme: card.theme
                    readonly property string actionText: modelData.text || qsTr("Open")
                    label: actionText.length > 24 ? actionText.slice(0, 23) + "…" : actionText
                    Accessible.name: actionText
                    Keys.onLeftPressed: card.focusAction(index - 1)
                    Keys.onRightPressed: card.focusAction(index + 1)
                    onClicked: card.actionRequested(modelData)
                }
            }
            BarButton {
                id: openButton
                theme: card.theme
                visible: card.banner
                label: qsTr("History")
                Accessible.name: qsTr("Open notifications")
                Keys.onLeftPressed: card.focusAction(actionButtons.count - 1)
                Keys.onRightPressed: card.focusAction(actionButtons.count + 1)
                onClicked: card.openRequested()
            }
            BarButton {
                id: dismissButton
                theme: card.theme
                label: card.banner ? qsTr("Hide") : qsTr("Dismiss")
                Keys.onLeftPressed: card.focusAction(actionButtons.count + (card.banner ? 0 : -1))
                Keys.onRightPressed: card.focusAction(0)
                onClicked: card.dismissRequested()
            }
        }
    }
}
