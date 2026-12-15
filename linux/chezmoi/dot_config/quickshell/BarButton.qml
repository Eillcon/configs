import QtQuick

Rectangle {
    id: button
    required property var theme
    property string label: ""
    property bool selected: false
    property bool occupied: false
    property bool pill: false
    signal clicked()
    activeFocusOnTab: true
    border.width: activeFocus ? 1 : 0
    border.color: pill && selected ? theme.background : theme.accent
    opacity: enabled ? 1 : 0.55
    Accessible.role: Accessible.Button
    Accessible.name: pill ? qsTr("Workspace %1").arg(label) : label
    Accessible.selected: selected
    Accessible.onPressAction: button.clicked()
    Keys.onSpacePressed: button.clicked()
    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: 10
        height: 2
        visible: button.occupied && !(button.pill && button.selected)
        color: button.selected ? button.theme.accent : button.theme.muted
    }
    implicitWidth: pill ? Math.max(selected ? 34 : 22, labelItem.implicitWidth + (selected ? 20 : 10))
                        : Math.max(26, labelItem.implicitWidth + 16)
    readonly property int motionDuration: theme.animationEnabled ? Math.max(0, Math.min(500, Number(theme.animationDuration ?? 150))) : 0
    Behavior on implicitWidth { enabled: button.pill && button.motionDuration > 0; NumberAnimation { duration: button.motionDuration; easing.type: Easing.OutCubic } }
    implicitHeight: pill ? 20 : 24
    radius: pill ? height / 2 : theme.radius
    color: pill && selected ? theme.accent : selected || occupied || mouse.containsMouse ? theme.surface : "transparent"
    Behavior on color { enabled: button.motionDuration > 0; ColorAnimation { duration: button.motionDuration } }
    Text {
        id: labelItem
        anchors.centerIn: parent
        text: button.label
        color: button.pill && button.selected ? button.theme.background
            : button.selected ? button.theme.accent
            : button.pill && !button.occupied ? button.theme.muted : button.theme.foreground
        font.family: button.theme.font
        font.pointSize: button.theme.size
        textFormat: Text.PlainText
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: button.clicked() }
}
