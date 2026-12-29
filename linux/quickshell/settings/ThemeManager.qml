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
    property bool creating: false
    property string choosing: ""
    property string newPreset: "minimal"
    property string newWallpaper: "f40"
    readonly property var names: editor.snapshot?.catalog?.[group] ?? ({})
    readonly property var keys: Object.keys(names)
    readonly property var details: editor.snapshot?.catalog?.themeDetails?.[selected] ?? null
    readonly property var presets: editor.snapshot?.catalog?.presets ?? ({})
    readonly property var wallpapers: editor.snapshot?.wallpapers ?? []
    readonly property string presetId: creating ? newPreset : details?.preset ?? ""
    readonly property string wallpaperId: creating ? newWallpaper : details?.wallpaper ?? ""
    readonly property bool canManage: !!editor.snapshot?.catalog && !editor.processing && !editor.dirty && !editor.catalogBlocked
    readonly property var colors: profile.colors
    readonly property var tokens: profile.style
    spacing: Math.max(2,tokens.padding/2)
    function selectProfile(id) {
        selected=id; name.text=names[id] ?? ""; deleteConfirm=false; choosing=""; creating=false
    }
    function beginNew() {
        creating=true; choosing=""; deleteConfirm=false; name.text=""
        newPreset=Object.keys(presets).includes("minimal") ? "minimal" : Object.keys(presets)[0] ?? ""
        newWallpaper=wallpapers.includes("f40") ? "f40" : wallpapers[0] ?? ""
        name.forceActiveFocus()
    }
    function choose(value) {
        const field=choosing
        choosing=""
        if (creating) {
            if (field==="preset") newPreset=value
            else newWallpaper=value
        } else if (value!==(field==="preset" ? presetId : wallpaperId)) {
            const fields={}
            fields[field]=value
            editor.manage("themes","configure",selected,"",fields)
        }
    }
    onGroupChanged: { selected=""; deleteConfirm=false; name.text=""; creating=false; choosing="" }
    Connections {
        target:root.editor
        function onCatalogManaged(change) {
            if (!change || change.group!==root.group) return
            root.choosing=""
            if (change.operation==="delete") root.selectProfile("")
            else root.selectProfile(change.id)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        UI.Button { Layout.fillWidth: true; appearance:root.profile; text:"Themes"; checked:root.group==="themes"; enabled:!root.editor.processing; onClicked:root.group="themes" }
        UI.Button { Layout.fillWidth: true; appearance:root.profile; text:"Presets"; checked:root.group==="presets"; enabled:!root.editor.processing; onClicked:root.group="presets" }
        UI.Button { appearance:root.profile; text:root.group==="themes" ? "+ New theme" : "+ New preset"; enabled:root.canManage && !root.creating; onClicked:root.beginNew() }
    }
    ListView {
        id: profiles
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        visible: !root.creating && !root.choosing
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
            onClicked: root.selectProfile(modelData)
            onDoubleClicked: { if (root.group==="themes" && root.canManage) root.selectTheme(modelData) }
        }
    }
    UI.DesktopText {
        visible:root.creating
        text:root.group==="themes" ? "New theme · inherits the chosen preset" : "New preset · starts with shared defaults"
        color:root.colors.textMuted; font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
        Layout.fillWidth:true; wrapMode:Text.Wrap
    }
    UI.Input {
        id: name
        Layout.fillWidth: true
        appearance:root.profile
        placeholderText:root.group==="themes" ? "Theme name" : "Preset name"
        enabled: (root.creating || !!root.selected) && root.canManage
        onTextEdited: root.deleteConfirm=false
    }
    RowLayout {
        visible:root.group==="themes" && (root.creating || !!root.details)
        Layout.fillWidth:true
        UI.Button {
            Layout.fillWidth:true; Layout.minimumWidth:0
            appearance:root.profile
            text:"Preset: "+(root.presets[root.presetId] ?? root.presetId)
            enabled:root.canManage; checked:root.choosing==="preset"
            onClicked:root.choosing=root.choosing==="preset" ? "" : "preset"
        }
        UI.Button {
            Layout.fillWidth:true; Layout.minimumWidth:0
            appearance:root.profile
            text:"Wallpaper: "+root.wallpaperId
            enabled:root.canManage; checked:root.choosing==="wallpaper"
            onClicked:root.choosing=root.choosing==="wallpaper" ? "" : "wallpaper"
        }
    }
    UI.DesktopText {
        visible:!!root.choosing && !root.creating
        Layout.fillWidth:true
        text:"Choose to save this "+root.choosing+" for "+(root.names[root.selected] ?? root.selected)+"."
        color:root.colors.textMuted; font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
        wrapMode:Text.Wrap
    }
    ChoicePicker {
        visible:!!root.choosing
        Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:0
        profile:root.profile
        options:root.choosing==="preset" ? Object.keys(root.presets) : root.wallpapers
        optionLabels:root.choosing==="preset" ? root.presets : ({})
        selected:root.choosing==="preset" ? root.presetId : root.wallpaperId
        wallpaperPreview:root.choosing==="wallpaper"
        fillChoices:true
        onChosen:value=>root.choose(value)
    }
    Item { Layout.fillHeight:true; visible:root.creating && !root.choosing }
    UI.DesktopText {
        visible:!root.creating && root.group==="themes" && !!root.details && root.selected===root.editor.snapshot?.theme && root.wallpaperId!==root.editor.snapshot?.appearance?.wallpaperId
        Layout.fillWidth:true
        text:"Session wallpaper override: "+(root.editor.snapshot?.appearance?.wallpaperId ?? "")
        color:root.colors.textMuted; font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
    }
    RowLayout {
        Layout.fillWidth:true
        visible:root.creating
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:"Cancel"; enabled:!root.editor.processing; onClicked:root.selectProfile(root.selected) }
        UI.Button {
            Layout.fillWidth:true; appearance:root.profile; text:root.group==="themes" ? "Create theme" : "Create preset"
            enabled:root.canManage && !!name.text.trim() && (root.group==="presets" || (!!root.newPreset && !!root.newWallpaper))
            onClicked:root.editor.manage(root.group,"create","",name.text,root.group==="themes" ? {preset:root.newPreset,wallpaper:root.newWallpaper} : {})
        }
    }
    UI.Button { Layout.fillWidth:true; visible:!root.creating && root.group==="themes"; appearance:root.profile; text:"Select theme"; enabled:!!root.selected && root.canManage; onClicked:root.selectTheme(root.selected) }
    RowLayout {
        Layout.fillWidth: true
        visible:!root.creating
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:"Duplicate"; enabled: !!root.selected && !!name.text.trim() && root.canManage; onClicked:root.editor.manage(root.group,"duplicate",root.selected,name.text) }
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:"Rename"; enabled: !!root.selected && !!name.text.trim() && root.canManage; onClicked:root.editor.manage(root.group,"rename",root.selected,name.text) }
        UI.Button {
            Layout.fillWidth:true
            appearance:root.profile
            text:root.deleteConfirm?"Confirm delete":"Delete"
            enabled: !!root.selected && root.canManage && !(root.group==="themes" && [root.editor.snapshot?.theme,"f40"].includes(root.selected)) && !(root.group==="presets" && root.selected==="minimal")
            onClicked: {
                if (root.deleteConfirm) root.editor.manage(root.group,"delete",root.selected,"")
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
