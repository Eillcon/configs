import QtQuick
import QtQuick.Controls.Basic as C
import "../core"

C.Popup {
    padding: Style.padding
    focus: true
    background: Surface {}
    closePolicy: C.Popup.CloseOnEscape | C.Popup.CloseOnPressOutside
}
