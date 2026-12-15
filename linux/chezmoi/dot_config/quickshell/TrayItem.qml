import QtQuick

Rectangle {
    id: button
    required property var item
    required property var theme
    required property var menuWindow
    property bool needsAttention: false
    readonly property string title: item.tooltipTitle || item.title || item.id || qsTr("Tray item")

    implicitWidth: implicitHeight
    implicitHeight: 24
    radius: theme.radius
    color: pointer.containsMouse || activeFocus ? theme.surface : "transparent"
    border.color: theme.accent
    border.width: activeFocus || needsAttention ? 1 : 0
    activeFocusOnTab: true

    function openMenu() {
        if (!item.hasMenu || !menuWindow) return;
        const position = mapToItem(null, width / 2, height);
        item.display(menuWindow, Math.round(position.x), Math.round(position.y));
    }

    function activateItem() {
        if (item.onlyMenu) openMenu();
        else item.activate();
    }

    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: item.tooltipDescription ?? ""
    Accessible.onPressAction: activateItem()
    Keys.onReturnPressed: activateItem()
    Keys.onEnterPressed: activateItem()
    Keys.onSpacePressed: activateItem()
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Menu && !(event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))
            return;
        openMenu();
        event.accepted = true;
    }

    Image {
        id: icon
        anchors.centerIn: parent
        width: Math.max(1, parent.width - 6)
        height: Math.max(1, parent.height - 6)
        source: button.item.icon || ""
        sourceSize.width: width
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
    }

    Text {
        anchors.centerIn: parent
        visible: icon.status !== Image.Ready
        text: button.title.charAt(0).toUpperCase()
        color: button.theme.foreground
        font.family: button.theme.font
        font.pointSize: button.theme.size
        textFormat: Text.PlainText
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) button.openMenu();
            else if (mouse.button === Qt.MiddleButton) button.item.secondaryActivate();
            else button.activateItem();
        }
        onWheel: wheel => {
            const horizontal = Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y);
            const delta = horizontal ? wheel.angleDelta.x : wheel.angleDelta.y;
            if (delta) button.item.scroll(delta, horizontal);
        }
    }
}
