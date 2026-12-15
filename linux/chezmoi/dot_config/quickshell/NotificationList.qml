import QtQuick
import QtQuick.Layouts

FocusScope {
    id: centre
    required property var theme
    required property var history
    readonly property var results: {
        const query = filter.text.trim().toLowerCase();
        if (!query) return history.entries;
        const terms = query.split(/\s+/);
        return history.entries.filter(entry => {
            const text = (entry.title + "\n" + entry.body).toLowerCase();
            return terms.every(term => text.includes(term));
        });
    }

    function focusSearch() { filter.forceActiveFocus(); }

    function select(delta, focusActions) {
        if (!results.length) return;
        list.currentIndex = Math.min(results.length - 1, Math.max(0, list.currentIndex + delta));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
        if (focusActions) list.currentItem?.focusActions();
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: centre.theme.radius
            color: centre.theme.surface
            border.color: centre.theme.accent
            border.width: filter.activeFocus ? 1 : 0

            TextInput {
                id: filter
                objectName: "notificationSearch"
                anchors.fill: parent
                anchors.margins: 7
                color: centre.theme.foreground
                font.family: centre.theme.font
                font.pointSize: centre.theme.size
                Accessible.name: qsTr("Search notification history")
                selectByMouse: true
                clip: true
                onTextEdited: {
                    list.currentIndex = centre.results.length ? 0 : -1;
                    list.positionViewAtBeginning();
                }
                Keys.onDownPressed: centre.select(1, false)
                Keys.onUpPressed: centre.select(-1, false)
                onAccepted: list.currentItem?.focusActions()
            }

            Text {
                anchors.left: filter.left
                anchors.verticalCenter: parent.verticalCenter
                visible: !filter.text
                text: qsTr("Search notifications…")
                color: centre.theme.muted
                font.family: centre.theme.font
                font.pointSize: centre.theme.size
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: centre.results
            clip: true
            spacing: 4

            Text {
                anchors.centerIn: parent
                visible: !list.count
                text: filter.text.trim() ? qsTr("No matching notifications") : qsTr("No notifications")
                color: centre.theme.muted
                font.family: centre.theme.font
                font.pointSize: centre.theme.size
            }

            delegate: NotificationCard {
                required property var modelData
                required property int index
                width: list.width
                height: implicitHeight
                theme: centre.theme
                entry: modelData
                selected: list.currentIndex === index
                onActionRequested: action => action.invoke()
                onMoveRequested: delta => {
                    list.currentIndex = index;
                    centre.select(delta, true);
                }
                onDismissRequested: {
                    centre.focusSearch();
                    centre.history.remove(modelData);
                }
            }
        }
    }
}
