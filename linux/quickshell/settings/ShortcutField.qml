import QtQuick
import QtQuick.Layouts
import "../components" as UI

Rectangle {
    id: root
    required property var profile
    required property var entry
    property string value: entry.key
    property bool changed: false
    property bool capturing: false
    signal edited(string value)
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    height: row.implicitHeight + tokens.padding
    radius: tokens.radius
    color: colors.surface
    function chord(event) {
        const special = {}
        special[Qt.Key_Return]="RETURN"; special[Qt.Key_Enter]="RETURN"; special[Qt.Key_Tab]="TAB"
        special[Qt.Key_Space]="SPACE"; special[Qt.Key_Left]="LEFT"; special[Qt.Key_Right]="RIGHT"
        special[Qt.Key_Up]="UP"; special[Qt.Key_Down]="DOWN"; special[Qt.Key_Delete]="DELETE"
        special[Qt.Key_Backspace]="BACKSPACE"; special[Qt.Key_Home]="HOME"; special[Qt.Key_End]="END"
        special[Qt.Key_PageUp]="PAGE_UP"; special[Qt.Key_PageDown]="PAGE_DOWN"
        special[Qt.Key_Slash]="SLASH"; special[Qt.Key_Period]="PERIOD"; special[Qt.Key_Print]="PRINT"
        let key = special[event.key]
        if (!key && event.key >= Qt.Key_A && event.key <= Qt.Key_Z) key=String.fromCharCode(event.key)
        if (!key && event.key >= Qt.Key_0 && event.key <= Qt.Key_9) key=String.fromCharCode(event.key)
        if (!key && event.key >= Qt.Key_F1 && event.key <= Qt.Key_F35) key="F"+(event.key-Qt.Key_F1+1)
        if (!key) return ""
        const parts=[]
        if (event.modifiers & Qt.AltModifier) parts.push("ALT")
        if (event.modifiers & Qt.ControlModifier) parts.push("CTRL")
        if (event.modifiers & Qt.ShiftModifier) parts.push("SHIFT")
        if (event.modifiers & Qt.MetaModifier) parts.push("SUPER")
        return parts.concat([key]).join("+")
    }
    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: root.tokens.padding/2
        UI.DesktopText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.entry.label.replace(/([a-z])([A-Z])/g, "$1 $2") + (root.entry.editable ? "" : " · " + root.entry.category)
            font.family: root.tokens.fontFamily
            font.pixelSize: root.tokens.terminalFontSize
            color: root.colors.text
            wrapMode: Text.Wrap
        }
        UI.Button {
            id: capture
            appearance: root.profile
            Layout.preferredWidth: root.width*0.37
            Layout.minimumWidth: 0
            text: root.capturing ? "Press shortcut…" : root.value || "Unassigned"
            enabled: root.entry.editable
            onClicked: { root.capturing = true; forceActiveFocus() }
            onActiveFocusChanged: if (!activeFocus) root.capturing = false
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (!root.capturing) return
                event.accepted = true
                if (event.key === Qt.Key_Escape) { root.capturing = false; return }
                const key = root.chord(event)
                if (key) { root.edited(key); root.capturing = false }
            }
        }
        UI.Button {
            visible: root.entry.editable
            appearance: root.profile
            text: "Clear"
            enabled: root.value !== ""
            onClicked: root.edited("")
        }
        UI.Button {
            visible: root.entry.editable
            appearance: root.profile
            text: "Undo"
            enabled: root.changed
            onClicked: root.edited(root.entry.key)
        }
    }
}
