import QtQuick as Q
import "../core"

Q.Text {
    font.family: Style.family
    font.pointSize: Style.size
    color: Theme.ink
    elide: Q.Text.ElideRight
    textFormat: Q.Text.PlainText
    verticalAlignment: Q.Text.AlignVCenter
}
