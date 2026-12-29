import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../components" as UI

ColumnLayout {
    id: root
    required property var profile
    required property var editor
    property string editTarget: "theme"
    property bool catalogBlocked: false
    signal editProfile(string kind,string id)
    signal selectTheme(string id)
    readonly property var tokens:profile.style
    readonly property var colors:profile.colors
    readonly property string selected:editTarget==="theme" ? editor.selectedTheme?.id ?? "" : editor.selectedPreset?.id ?? ""
    readonly property string group:editTarget==="theme" ? "themes" : "presets"
    readonly property var selectedSource:editTarget==="theme" ? editor.selectedTheme?.source : editor.selectedPreset?.source
    readonly property bool canManage:!!editor.snapshot?.catalog && !editor.processing && !editor.dirty && !catalogBlocked
    readonly property var cards: {
        const result=[]
        const themes=editor.snapshot?.themeProfiles ?? Settings.themeCatalog
        for (const id of Object.keys(themes)) {
            const entry=themes[id]
            const a=entry.appearance ?? entry
            result.push({id:id,kind:"theme",appearance:a,wallpaper:a.wallpaperId})
        }
        const presets=editor.snapshot?.presetProfiles ?? (editor.snapshot?.preset ? {[editor.snapshot.preset.id]:editor.snapshot.preset} : {})
        for (const id of Object.keys(presets)) {
            const entry=presets[id]
            const a=entry.appearance ?? Settings.appearance
            result.push({id:id,kind:"preset",appearance:a,wallpaper:entry.source?.wallpaper ?? ""})
        }
        return result
    }
    readonly property var navigableCards: cards.filter(c=>c.kind===editTarget)
    readonly property bool canStep: navigableCards.length>1 && !!editor.snapshot && !editor.busy && !operation &&
        !Object.values(editor.changes).some(e=>e.target===editTarget)
    function ensureSelected() {
        const index=cards.findIndex(c=>c.kind===editTarget && c.id===selected)
        if (index>=0) profiles.positionViewAtIndex(index,ListView.Contain)
    }
    function step(direction) {
        if (!canStep) return false
        const index=navigableCards.findIndex(c=>c.id===selected)
        const next=navigableCards[index<0 ? (direction>0 ? 0 : navigableCards.length-1) : (index+direction+navigableCards.length)%navigableCards.length]
        pick(next.kind,next.id)
        Qt.callLater(ensureSelected)
        return true
    }
    onSelectedChanged: Qt.callLater(ensureSelected)
    onEditTargetChanged: Qt.callLater(ensureSelected)
    property string operation:""
    property string createGroup:"themes"
    property bool deleteConfirm:false
    property var restoreState:null
    spacing:Math.max(2,Math.round(tokens.padding/2))
    function navigation() { return {group:group,selected:selected,theme:editor.selectedTheme?.id,preset:editor.selectedPreset?.id,scroll:profiles.contentX} }
    function restoreNavigation(n) { restoreState=n; restoreTimer.restart() }
    Timer {
        id:restoreTimer; interval:100; repeat:true
        onTriggered:{
            if (!root.editor.snapshot || !root.restoreState) return
            const n=root.restoreState
            if (n.theme) root.editor.chooseTheme(n.theme)
            if (n.preset) root.editor.choosePreset(n.preset)
            else if (n.group==="presets" && n.selected) root.editor.choosePreset(n.selected)
            if (!n.theme && n.group==="themes" && n.selected) root.editor.chooseTheme(n.selected)
            profiles.contentX=Math.max(0,Math.min(n.scroll ?? 0,Math.max(0,profiles.contentWidth-profiles.width)))
            root.restoreState=null; stop()
        }
    }
    function pick(kind,id) { operation=""; deleteConfirm=false; editProfile(kind,id) }
    function begin(action,group) {
        operation=action; createGroup=group; deleteConfirm=false
        name.text=action==="create" ? "" : action==="duplicate" ? (selectedSource?.name ?? selected)+" copy" : selectedSource?.name ?? ""
        name.forceActiveFocus()
    }
    Connections {
        target:root.editor
        function onCatalogManaged(change) {
            if (!change) return
            root.operation=""; root.deleteConfirm=false
            if (change.operation==="delete") {
                root.editor.chooseTheme(root.editor.snapshot.theme)
                root.editor.choosePreset(root.editor.snapshot.preset?.id)
                root.editProfile("theme",root.editor.snapshot.theme)
            } else root.pick(change.group==="themes" ? "theme" : "preset",change.id)
        }
    }
    RowLayout {
        Layout.fillWidth:true
        spacing:root.spacing
        UI.Button {
            Layout.preferredWidth:root.tokens.terminalFontSize*2.8
            Layout.alignment:Qt.AlignVCenter
            id:previousProfileButton
            appearance:root.profile; text:"‹"
            enabled:root.canStep; onClicked:root.step(-1)
            UI.ThemeTooltip { appearance:root.profile; visible:previousProfileButton.hovered; text:"Previous "+root.editTarget }
        }
    ListView {
        id:profiles
        Layout.fillWidth:true
        Layout.preferredHeight:root.tokens.terminalFontSize*10+root.spacing*4
        orientation:ListView.Horizontal
        model:root.cards
        clip:true
        spacing:root.spacing
        boundsBehavior:Flickable.StopAtBounds
        boundsMovement:Flickable.StopAtBounds
        WheelHandler {
            target:null
            acceptedDevices:PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel:event=>{
                const d=event.pixelDelta.x || event.pixelDelta.y || (event.angleDelta.x || event.angleDelta.y)/120*root.tokens.terminalFontSize*7
                profiles.contentX=Math.max(0,Math.min(Math.max(0,profiles.contentWidth-profiles.width),profiles.contentX-d))
                event.accepted=true
            }
        }
        delegate:UI.Button {
            id:card
            required property var modelData
            readonly property var visual: modelData.kind==="theme" && modelData.id===root.editor.selectedTheme?.id && root.editor.themePreview ? root.editor.themePreview : modelData.kind==="preset" && modelData.id===root.editor.selectedPreset?.id && root.editor.presetPreview ? root.editor.presetPreview : modelData.appearance
            readonly property var pendingWallpaper: modelData.kind==="preset" && modelData.id===root.editor.selectedPreset?.id ? root.editor.pending("wallpaper","wallpaper","","preset") : null
            readonly property string wallpaper: modelData.kind==="theme" ? visual.wallpaperId : pendingWallpaper ? pendingWallpaper.value ?? "" : modelData.wallpaper
            readonly property bool active: modelData.kind==="theme" && modelData.id===root.editor.snapshot?.theme
            width:root.tokens.terminalFontSize*14
            height:ListView.view.height
            padding:root.spacing
            appearance:root.profile
            checked:root.editTarget===modelData.kind && root.selected===modelData.id
            enabled: !root.editor.busy
            onClicked:root.pick(modelData.kind,modelData.id)
            onDoubleClicked:if (modelData.kind==="theme" && root.canManage) root.selectTheme(modelData.id)
            contentItem:ColumnLayout {
                spacing:root.spacing
                Rectangle {
                    Layout.fillWidth:true; Layout.fillHeight:true
                    Layout.minimumHeight:0
                    color:card.visual.colors.background; radius:root.tokens.radius; clip:true
                    Image {
                        anchors.fill:parent
                        visible:!!card.wallpaper
                        source:visible ? "file://"+Quickshell.env("HOME")+"/.local/share/wallpapers/"+card.wallpaper+".webp" : ""
                        sourceSize.width:Math.ceil(card.width*2)
                        asynchronous:true
                        fillMode:Image.PreserveAspectCrop
                    }
                    UI.DesktopText {
                        anchors.centerIn:parent
                        visible:!card.wallpaper
                        text:"Aa"; font.family:card.visual.style.fontFamily
                        font.pixelSize:root.tokens.terminalFontSize*3
                        color:card.visual.colors.text
                    }
                }
                RowLayout {
                    Layout.fillWidth:true; spacing:Math.max(1,root.spacing/2)
                    Repeater {
                        model:["background","surface","text","accent","red","green","blue"]
                        Rectangle {
                            required property string modelData
                            Layout.fillWidth:true; Layout.preferredHeight:root.tokens.terminalFontSize*0.8
                            color:card.visual.colors[modelData]
                            radius:Math.min(root.tokens.radius,height/2)
                            border.color:root.colors.border; border.width:Math.min(1,root.tokens.borderWidth)
                        }
                    }
                }
                UI.DesktopText {
                    Layout.fillWidth:true
                    text:(card.modelData.kind==="preset" ? "Preset · " : "")+card.visual.name+(card.active ? " · Active" : "")
                    font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
                    font.bold:true; color:card.checked ? root.colors.accentText : root.colors.text
                    elide:Text.ElideRight
                }
                UI.DesktopText {
                    Layout.fillWidth:true
                    text:card.visual.style.fontFamily
                    font.family:card.visual.style.fontFamily; font.pixelSize:root.tokens.terminalFontSize
                    color:card.checked ? root.colors.accentText : root.colors.textMuted
                    elide:Text.ElideRight
                }
            }
        }
    }
        UI.Button {
            Layout.preferredWidth:root.tokens.terminalFontSize*2.8
            Layout.alignment:Qt.AlignVCenter
            id:nextProfileButton
            appearance:root.profile; text:"›"
            enabled:root.canStep; onClicked:root.step(1)
            UI.ThemeTooltip { appearance:root.profile; visible:nextProfileButton.hovered; text:"Next "+root.editTarget }
        }
    }
    RowLayout {
        Layout.fillWidth:true
        visible:!root.operation
        UI.Button { Layout.fillWidth:true; Layout.minimumWidth:0; appearance:root.profile; text:"+ Theme"; enabled:root.canManage; onClicked:root.begin("create","themes") }
        UI.Button { Layout.fillWidth:true; Layout.minimumWidth:0; appearance:root.profile; text:"+ Preset"; enabled:root.canManage; onClicked:root.begin("create","presets") }
        UI.Button { Layout.fillWidth:true; Layout.minimumWidth:0; appearance:root.profile; text:"Use theme"; visible:root.editTarget==="theme" && root.selected!==root.editor.snapshot?.theme; enabled:root.canManage && !!root.selected; onClicked:root.selectTheme(root.selected) }
        UI.Button { Layout.fillWidth:true; Layout.minimumWidth:0; appearance:root.profile; text:"Duplicate"; enabled:root.canManage && !!root.selected; onClicked:root.begin("duplicate",root.group) }
        UI.Button { Layout.fillWidth:true; Layout.minimumWidth:0; appearance:root.profile; text:"Rename"; enabled:root.canManage && !!root.selected; onClicked:root.begin("rename",root.group) }
        UI.Button {
            Layout.fillWidth:true; Layout.minimumWidth:0
            appearance:root.profile; text:root.deleteConfirm?"Confirm":"Delete"
            enabled:root.canManage && !!root.selected && !(root.group==="themes" && [root.editor.snapshot?.theme,"f40"].includes(root.selected)) && !(root.group==="presets" && root.selected==="minimal")
            onClicked:if (root.deleteConfirm) root.editor.manage(root.group,"delete",root.selected,""); else root.deleteConfirm=true
        }
    }
    RowLayout {
        Layout.fillWidth:true
        visible:!!root.operation
        UI.Input { id:name; Layout.fillWidth:true; appearance:root.profile; placeholderText:root.createGroup==="themes"?"Theme name":"Preset name"; enabled:root.canManage }
        UI.Button { appearance:root.profile; text:"Cancel"; enabled:!root.editor.processing; onClicked:root.operation="" }
        UI.Button {
            appearance:root.profile
            text:root.operation==="create" ? "Create" : root.operation==="duplicate" ? "Duplicate" : "Rename"
            enabled:root.canManage && !!name.text.trim()
            onClicked:{
                const fields=root.operation==="create" && root.createGroup==="themes" ? {preset:root.editor.selectedPreset?.id ?? "minimal",wallpaper:root.editor.selectedTheme?.appearance?.wallpaperId ?? "f40"} : {}
                root.editor.manage(root.createGroup,root.operation,root.operation==="create" ? "" : root.selected,name.text,fields)
            }
        }
    }
}
