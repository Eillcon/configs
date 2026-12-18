import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.TextField {
    id: control
    padding: Style.padding
    font.family: Style.family
    font.pointSize: Style.size
    color: Theme.ink
    placeholderTextColor: Theme.muted
    selectionColor: Theme.accent
    selectedTextColor: Theme.colors.accentText
    background: Surface { border.color: control.activeFocus ? Theme.accent : Theme.border }
}
