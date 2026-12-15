import QtQuick

Rectangle {
    id: button
    required property var theme
    property string label: ""
    property bool selected: false
    property bool occupied: false
    signal clicked()
    activeFocusOnTab: true
    border.width: activeFocus ? 1 : 0
    border.color: button.theme.accent
    opacity: enabled ? 1 : 0.55
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: button.clicked()
    Keys.onSpacePressed: button.clicked()
    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: 10
        height: 2
        visible: button.occupied
        color: button.selected ? button.theme.accent : button.theme.muted
    }
    implicitWidth: Math.max(26, labelItem.implicitWidth + 16)
    implicitHeight: 24
    radius: button.theme.radius
    color: selected || mouse.containsMouse ? button.theme.surface : "transparent"
    Text {
        id: labelItem
        anchors.centerIn: parent
        text: button.label
        color: button.selected ? button.theme.accent : button.theme.foreground
        font.family: button.theme.font
        font.pointSize: button.theme.size
        textFormat: Text.PlainText
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: button.clicked() }
}
