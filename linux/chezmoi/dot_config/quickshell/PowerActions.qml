import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: power
    required property var theme
    property string pending: ""
    property Item searchInput: null
    signal requested(string action)

    function focusFirst() {
        lockButton.forceActiveFocus();
    }

    function confirm(action) {
        pending = action;
        cancelButton.forceActiveFocus();
    }

    function cancel() {
        pending = "";
        focusFirst();
    }

    RowLayout {
        visible: power.pending === ""
        Layout.fillWidth: true
        BarButton {
            id: lockButton
            theme: power.theme
            label: qsTr("Lock")
            Accessible.name: qsTr("Lock screen")
            KeyNavigation.backtab: power.searchInput
            KeyNavigation.right: sleepButton
            onClicked: power.requested("lock")
        }
        BarButton {
            id: sleepButton
            theme:power.theme
            label:qsTr("Sleep")
            KeyNavigation.right:logoutButton
            onClicked:power.confirm("sleep")
        }
        BarButton {
            id: logoutButton
            theme: power.theme
            label: qsTr("Log out")
            KeyNavigation.right: restartButton
            onClicked: power.confirm("logout")
        }
        BarButton {
            id: restartButton
            theme: power.theme
            label: qsTr("Restart")
            KeyNavigation.right: shutdownButton
            onClicked: power.confirm("reboot")
        }
        BarButton {
            id: shutdownButton
            theme: power.theme
            label: qsTr("Shut down")
            KeyNavigation.right: lockButton
            onClicked: power.confirm("poweroff")
        }
    }

    RowLayout {
        visible: power.pending !== ""
        Layout.fillWidth: true
        Keys.onEscapePressed: power.cancel()
        Text {
            Layout.fillWidth: true
            text: ({ sleep: qsTr("Suspend the system?"), logout: qsTr("Log out?"), reboot: qsTr("Restart?"), poweroff: qsTr("Shut down?") })[power.pending] ?? ""
            color: power.theme.foreground
            font.family: power.theme.font
            font.pointSize: power.theme.size
        }
        BarButton {
            id: cancelButton
            theme: power.theme
            label: qsTr("Cancel")
            KeyNavigation.right: confirmButton
            onClicked: power.cancel()
        }
        BarButton {
            id: confirmButton
            theme: power.theme
            label: qsTr("Confirm")
            onClicked: power.requested(power.pending)
        }
    }
}
