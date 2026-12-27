import QtQuick
import "../core"
Column {
    property alias title: heading.text
    spacing: Style.gap
    Heading { id: heading }
}
