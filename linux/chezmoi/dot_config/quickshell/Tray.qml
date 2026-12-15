import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray

RowLayout {
    id: tray
    required property var theme
    required property var menuWindow
    property bool showEmptyButton: false
    property bool emptySelected: false
    property int inlineLimit: activeItems.length
    readonly property var activeItems: Array.from(SystemTray.items.values).filter(item => item.status !== Status.Passive)
    signal emptyClicked()
    visible: showEmptyButton || activeItems.length > 0
    spacing: 2

    BarButton {
        theme: tray.theme
        visible: tray.showEmptyButton && (tray.activeItems.length === 0 || tray.activeItems.length > tray.inlineLimit)
        selected: tray.emptySelected
        label: tray.activeItems.length > 0 ? qsTr("+%1").arg(tray.activeItems.length - tray.inlineLimit) : qsTr("Tray")
        Accessible.name: qsTr("System tray")
        onClicked: tray.emptyClicked()
    }

    Repeater {
        model: tray.activeItems.slice(0, tray.inlineLimit)
        TrayItem {
            required property var modelData
            theme: tray.theme
            menuWindow: tray.menuWindow
            item: modelData
            needsAttention: modelData.status === Status.NeedsAttention
        }
    }
}
