import QtQuick.Controls.Basic as C
import "../core"

C.ScrollView {
    clip: true
    contentWidth: availableWidth
    C.ScrollBar.vertical: C.ScrollBar {
        contentItem: Surface { implicitWidth: Style.gap; color: Theme.muted }
    }
}
