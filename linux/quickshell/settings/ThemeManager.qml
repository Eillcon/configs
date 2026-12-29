import QtQuick
import QtQuick.Layouts
import "../components" as UI

ColumnLayout {
    id: root
    required property var profile
    required property var editor
    signal selectTheme(string id)
    function navigation() { return {group:group,selected:selected,scroll:profiles.contentY,name:name.text} }
    property var restoreState: null
    function restoreNavigation(n) { group=n.group ?? "themes"; restoreState=n; restoreTimer.restart() }
    Timer { id: restoreTimer; interval: 150; repeat:true; onTriggered: { if (!root.editor.snapshot) return; root.selected=root.restoreState.selected ?? ""; name.text=root.restoreState.name ?? root.names[root.selected] ?? ""; profiles.contentY=Math.max(0,Math.min(root.restoreState.scroll ?? 0, Math.max(0,profiles.contentHeight-profiles.height))); root.restoreState=null; stop() } }
    property string group: "themes"
    property string selected: ""
    property bool deleteConfirm: false
    readonly property var names: editor.snapshot?.catalog?.[group] ?? ({})
    readonly property var keys: Object.keys(names)
    readonly property var colors: profile.colors
    readonly property var tokens: profile.style
    spacing: Math.max(2,tokens.padding/2)
    onGroupChanged: { selected=""; deleteConfirm=false; name.text="" }
    RowLayout {
        Layout.fillWidth: true
        UI.Button { Layout.fillWidth: true; appearance:root.profile; text:"Themes"; checked:root.group==="themes"; onClicked:root.group="themes" }
        UI.Button { Layout.fillWidth: true; appearance:root.profile; text:"Presets"; checked:root.group==="presets"; onClicked:root.group="presets" }
    }
    ListView {
        id: profiles
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        model: root.keys
        spacing: root.spacing
        delegate: UI.Button {
            required property string modelData
            width: ListView.view.width
            appearance:root.profile
            text:root.names[modelData]+(root.group==="themes" && root.editor.snapshot?.theme===modelData ? " · Active" : "")
            checked:root.selected===modelData
            alignment: Qt.AlignLeft
            onClicked: { root.selected=modelData; name.text=root.names[modelData]; root.deleteConfirm=false }
            onDoubleClicked: { if (root.group==="themes" && !root.editor.processing && !root.editor.dirty) root.selectTheme(modelData) }
        }
    }
    UI.Button { Layout.fillWidth:true; visible:root.group==="themes"; appearance:root.profile; text:"Select theme"; enabled:!!root.selected && !root.editor.processing && !root.editor.dirty; onClicked:root.selectTheme(root.selected) }
    UI.Input {
        id: name
        Layout.fillWidth: true
        appearance:root.profile
        placeholderText:"Profile name"
        enabled: !!root.selected && !root.editor.busy && !root.editor.dirty
        onTextEdited: root.deleteConfirm=false
    }
    RowLayout {
        Layout.fillWidth: true
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:"Duplicate"; enabled: !!root.selected && !!name.text.trim() && !root.editor.busy && !root.editor.dirty; onClicked:root.editor.manage(root.group,"duplicate",root.selected,name.text) }
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:"Rename"; enabled: !!root.selected && !!name.text.trim() && !root.editor.busy && !root.editor.dirty; onClicked:root.editor.manage(root.group,"rename",root.selected,name.text) }
        UI.Button {
            Layout.fillWidth:true
            appearance:root.profile
            text:root.deleteConfirm?"Confirm delete":"Delete"
            enabled: !!root.selected && !root.editor.busy && !root.editor.dirty && !(root.group==="themes" && [root.editor.snapshot?.theme,"f40"].includes(root.selected)) && !(root.group==="presets" && root.selected==="minimal")
            onClicked: {
                if (root.deleteConfirm) { root.editor.manage(root.group,"delete",root.selected,""); root.selected=""; root.deleteConfirm=false; name.text="" }
                else root.deleteConfirm=true
            }
        }
    }
    UI.DesktopText {
        visible: editor.dirty
        text:"Apply or cancel your theme edits before managing profiles."
        color:root.colors.textMuted
        font.family:root.tokens.fontFamily
        font.pixelSize:root.tokens.terminalFontSize
    }
}
