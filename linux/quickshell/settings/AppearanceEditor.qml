import QtQuick
import QtQuick.Layouts
import "../core"
import "../components" as UI

ColumnLayout {
    id: root
    required property var editor
    required property var profile
    signal themeRequested()
    signal applyRequested()
    signal selectTheme(string id)
    property string editTarget: "theme"
    property real restoreScroll: -1
    function navigation() { return {category:category,scope:selectedScope,target:editTarget,managing:managing,manager:manager.navigation(),scroll:fields.contentY} }
    function restoreNavigation(n) {
        category=n.category ?? 0; selectedScope=n.scope ?? ""; editTarget=n.target ?? "theme"; managing=!!n.managing; manager.restoreNavigation(n.manager ?? {}); restoreScroll=n.scroll ?? 0; restoreTimer.restart()
    }
    Timer { id: restoreTimer; interval: 150; repeat: true; onTriggered: { if (!root.editor.snapshot) return; fields.contentY=Math.max(0,Math.min(root.restoreScroll,Math.max(0,fields.contentHeight-fields.height))); root.restoreScroll=-1; stop() } }
    property bool catalogBlocked: false
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int gap: Math.max(2, Math.round(tokens.padding / 2))
    property string query: ""
    property bool advanced: false
    property bool managing: false
    property bool reviewing: false
    property int category: 0
    property string selectedScope: ""
    readonly property var groups: ["style", "colors", "panel", "preset", "wallpaper"]
    readonly property string groupName: groups[category]
    readonly property var editSource: editTarget==="preset" ? editor.snapshot?.preset?.source : editor.snapshot?.source
    function ownsTarget() { return editTarget==="preset" && groupName!=="preset" ? "preset" : "theme" }
    readonly property var componentOptions: [""].concat(editor.snapshot?.components ?? [])
    readonly property var appearance: editor.snapshot?.appearance
    readonly property var previewProfile: editor.resolvedPreview ?? appearance
    onCategoryChanged: if (scopeMenu) scopeMenu.visible = false
    function humanize(value) {
        const s = value.replace(/([a-z])([A-Z])/g, "$1 $2")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }
    function scope() { return category === 0 || category === 1 ? selectedScope : "" }
    function resolved(key) {
        if (!appearance) return ""
        if (groupName === "preset") return editor.snapshot.source.preset || "minimal"
        if (ownsTarget()==="preset" && raw(key)!==undefined) return raw(key)
        if (groupName === "wallpaper") return appearance.wallpaperId
        const scopeName = scope()
        const section = scopeName ? (appearance.components[scopeName] || appearance)[groupName] : appearance[groupName]
        return section?.[key]
    }
    function raw(key) {
        if (!editor.snapshot) return undefined
        if (groupName === "preset") return editor.snapshot.source.preset
        if (groupName === "wallpaper") return editSource?.wallpaper
        const parent = scope() ? editSource?.components?.[scope()] : editSource
        return parent?.[groupName]?.[key]
    }
    function value(key) {
        const draft = editor.pending(groupName, key, scope(), ownsTarget())
        return draft ? draft.value : resolved(key)
    }
    function change(key, text, kind) {
        editor.change(groupName, key, scope(), text, kind, ownsTarget())
    }
    readonly property bool footerFits: footer.y >= 0 && footer.y + footer.height <= height + 1 && footer.width <= width + 1
    spacing: gap

    RowLayout {
        Layout.fillWidth: true
        UI.DesktopText {
            Layout.fillWidth: true
            text: editor.snapshot ? editor.snapshot.appearance.name + " · " + editor.snapshot.appearance.paletteMode : "Loading theme…"
            color: root.colors.text
            font.family: root.tokens.fontFamily
            font.pointSize: root.tokens.terminalFontSize
        }
        UI.Button { appearance: root.profile; text: root.managing ? "Back" : "Manage"; enabled: !editor.processing && (!root.catalogBlocked || root.managing); onClicked: root.managing = !root.managing }
        UI.Button {
            appearance: root.profile
            text: "Themes"
            enabled: !editor.processing && !editor.dirty && !root.catalogBlocked
            onClicked: root.themeRequested()
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: !root.managing && root.category!==3
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:root.editor.targetLabel("theme"); checked:root.editTarget==="theme"; onClicked:root.editTarget="theme" }
        UI.Button { Layout.fillWidth:true; appearance:root.profile; text:root.editor.targetLabel("preset"); checked:root.editTarget==="preset"; enabled:!!root.editor.snapshot?.preset; onClicked:root.editTarget="preset" }
    }
    UI.DesktopText {
        Layout.fillWidth:true
        visible: !root.managing && root.ownsTarget()==="preset"
        text:"Shared by themes using this preset. Theme overrides take precedence."
        color:root.colors.textMuted; font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
        wrapMode:Text.Wrap; elide:Text.ElideNone
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: root.gap
        visible: !root.managing
        Repeater {
            model: ["Style", "Colours", "Panel", "Preset", "Wallpaper"]
            UI.Button {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                appearance: root.profile
                text: modelData
                checked: root.category === index
                checkable: true
                autoExclusive: true
                enabled: !editor.busy
                onClicked: root.category = index
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: !root.managing && root.category <= 1
        UI.DesktopText { text: "Scope"; color: root.colors.textMuted; font.family: root.tokens.fontFamily; font.pixelSize: root.tokens.terminalFontSize }
        UI.Button {
            Layout.fillWidth: true
            appearance: root.profile
            text: root.selectedScope ? root.humanize(root.selectedScope) : "Whole theme"
            enabled: !editor.busy
            onClicked: scopeMenu.visible = !scopeMenu.visible
        }
    }
    // A bounded in-layout scope chooser using the same themed buttons.
    ListView {
        id: scopeMenu
        boundsBehavior: Flickable.StopAtBounds
        WheelHandler { target: null; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: event => { scopeMenu.contentY = Math.max(0, Math.min(Math.max(0,scopeMenu.contentHeight-scopeMenu.height),scopeMenu.contentY-(event.pixelDelta.y || event.angleDelta.y/120*48))); event.accepted=true } }
        visible: false
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? Math.min(contentHeight, root.tokens.terminalFontSize * 10) : 0
        clip: true
        model: root.componentOptions
        spacing: root.gap
        delegate: UI.Button {
            required property string modelData
            width: ListView.view.width
            appearance: root.profile
            text: modelData ? root.humanize(modelData) : "Whole theme"
            onClicked: { root.selectedScope = modelData; scopeMenu.visible = false }
        }
    }
    UI.DesktopText {
        visible: !root.managing && root.category === 1 && root.appearance?.paletteMode === "wallpaper"
        Layout.fillWidth: true
        font.family: root.tokens.fontFamily
        font.pixelSize: root.tokens.terminalFontSize
        text: "Wallpaper mode derives base colours; fixed colour edits are saved for fixed mode."
        color: root.colors.textMuted
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
    }
    Rectangle {
        visible: !root.managing && !root.reviewing && root.category===0 && !!root.previewProfile
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? Math.min(72, root.tokens.terminalFontSize*4) : 0
        readonly property var sample: root.selectedScope ? (root.previewProfile?.components?.[root.selectedScope] ?? root.previewProfile) : root.previewProfile
        color: sample ? Qt.alpha(sample.colors.surface,sample.style.backgroundOpacity) : root.colors.surface
        radius: sample?.style?.radius ?? root.tokens.radius
        border.color: sample?.colors?.border ?? root.colors.border
        border.width: sample?.style?.borderWidth ?? 1
        clip: true
        UI.DesktopText {
            anchors.centerIn: parent
            text: "Live style sample"
            font.family: parent.sample?.style?.fontFamily ?? root.tokens.fontFamily
            font.pixelSize: parent.sample?.style?.terminalFontSize ?? root.tokens.terminalFontSize
            color: parent.sample?.colors?.text ?? root.colors.text
        }
    }
    ListView {
        id: fields
        property var lockedPicker: null
        interactive: !lockedPicker
        visible: !root.managing && !root.reviewing
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        spacing: root.gap
        boundsBehavior: Flickable.StopAtBounds
        model: editor.snapshot ? Settings.settingsMetadata[root.groupName].filter(s => (root.advanced || !s.advanced || root.query.length) && (s.label+" "+s.description+" "+s.key).toLowerCase().includes(root.query.toLowerCase().trim())) : []
        delegate: SettingField {
            id: fieldDelegate
            required property var modelData
            width: ListView.view.width
            onPickerHoveredChanged: { if (pickerHovered) fields.lockedPicker=fieldDelegate; else if (fields.lockedPicker===fieldDelegate) fields.lockedPicker=null }
            Component.onDestruction: if (fields.lockedPicker===fieldDelegate) fields.lockedPicker=null
            spec: modelData
            profile: root.profile
            original: root.value(spec.key) === null && root.previewProfile ? (root.groupName==="wallpaper" ? root.previewProfile.wallpaperId : root.groupName==="preset" ? "minimal" : (root.scope() ? root.previewProfile.components[root.scope()] ?? root.previewProfile : root.previewProfile)[root.groupName]?.[spec.key]) : root.resolved(spec.key)
            current: root.value(spec.key)
            overridden: root.raw(spec.key) !== undefined
            edited: !!root.editor.pending(root.groupName, spec.key, root.scope(), root.ownsTarget())
            availableChoices: spec.key === "preset" ? root.editor.snapshot?.presets ?? [] : spec.key === "wallpaper" ? root.editor.snapshot?.wallpapers ?? [] : root.editor.snapshot?.options?.[spec.key] ?? spec.choices ?? []
            wallpaperPreview: spec.key === "wallpaper"
            swatches: root.appearance?.colors ?? root.colors
            enabled: !root.editor.busy
            onValueEdited: (value, kind) => root.change(spec.key, value, kind)
            onResetRequested: root.editor.change(root.groupName, spec.key, root.scope(), null, "", root.ownsTarget())
        }
        onModelChanged: { if (root.restoreScroll>=0) restoreTimer.restart(); else positionViewAtBeginning() }
    }
    ListView {
        visible: root.reviewing && !root.managing
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        model: Object.values(editor.changes)
        spacing: root.gap
        delegate: UI.DesktopText {
            required property var modelData
            width: ListView.view.width
            text: root.editor.targetLabel(modelData.target) + (modelData.component ? " / "+modelData.component : "") + " / " + modelData.key + " → " + (modelData.value === null ? "inherit" : String(modelData.value))
            font.family: root.tokens.fontFamily
            font.pixelSize: root.tokens.terminalFontSize
            color: root.colors.text
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
    ThemeManager { id: manager; onSelectTheme: id => root.selectTheme(id); Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; visible: root.managing; enabled: !root.catalogBlocked; profile: root.profile; editor: root.editor }
    UI.DesktopText {
        visible: !editor.validDraft || editor.error !== "" || editor.message !== "" || editor.busy
        Layout.fillWidth: true
        font.family: root.tokens.fontFamily
        font.pixelSize: root.tokens.terminalFontSize
        text: editor.busy ? "Working…" : !editor.validDraft ? "Correct invalid values before preview or apply." : editor.error || editor.message
        color: editor.error || !editor.validDraft ? root.colors.red : root.colors.textMuted
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    RowLayout {
        id: footer
        Layout.fillWidth: true
        spacing: root.gap
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: "Cancel edits"; enabled: editor.dirty && !editor.processing; onClicked: { root.reviewing=false; editor.cancel() } }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: root.reviewing ? "Back" : "Review"; enabled: editor.dirty && !editor.busy && !root.managing; onClicked: root.reviewing=!root.reviewing }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: "Refresh preview"; enabled: editor.dirty && editor.validDraft && !editor.processing; onClicked: editor.request("preview") }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: "Apply"; enabled: editor.dirty && editor.validDraft && !editor.busy; onClicked: root.applyRequested() }
    }
}
