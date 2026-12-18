import QtQuick
import QtQuick.Layouts
import "../core"
RowLayout {
    property alias label: caption.text
    spacing: Style.padding
    DesktopText { id: caption; Layout.fillWidth: true }
}
