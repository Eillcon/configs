import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../components" as UI

ColumnLayout {
    id: root
    signal applyRequested()
    required property var service
    required property var themeEditor
    required property var profile
    required property int section
    property string query: ""
    property bool advanced: false
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int gap: Math.max(2, Math.round(tokens.padding/2))
    readonly property bool footerFits: footer.y >= 0 && footer.y + footer.height <= height+1
    readonly property var workspaceSpecs: Settings.desktopMetadata.filter(s => !["keyboardLayout","repeatDelay","repeatRate","pointerSensitivity","accelProfile","naturalScroll"].includes(s.key))
    readonly property var indicatorSpec: Settings.settingsMetadata.panel.find(s => s.key === "workspaceAppearance")
    readonly property var indicatorDraft: themeEditor.pending("panel", "workspaceAppearance", "")
    readonly property var inputSpecs: Settings.desktopMetadata.filter(s => ["keyboardLayout","repeatDelay","repeatRate","pointerSensitivity","accelProfile","naturalScroll"].includes(s.key))
    function matches(value) { return String(value).toLowerCase().includes(query.toLowerCase().trim()) }
    function hasDraft(key) { return Object.prototype.hasOwnProperty.call(service.fields,key) }
    function fieldValue(spec) { return hasDraft(spec.key) ? service.fields[spec.key] : service.snapshot?.values?.[spec.key] ?? spec.default }
    spacing: gap
    UI.DesktopText {
        visible: !service.snapshot
        text: service.busy ? "Loading settings…" : service.error || "Settings unavailable"
        color: root.colors.text
        font.family: root.tokens.fontFamily
        font.pixelSize: root.tokens.terminalFontSize
    }
    ListView {
        id: list
        property var lockedPicker: null
        interactive: !lockedPicker
        visible: !!service.snapshot && !service.diffRows
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        spacing: root.gap
        model: {
            if (!service.snapshot) return []
            if (root.section===1 || root.section===4) {
                const specs = root.section===1 ? root.workspaceSpecs : root.inputSpecs
                let fields = specs.filter(s => (root.advanced || !s.advanced || root.query.length) && root.matches(s.label+" "+s.description)).map(s=>({type:"field",spec:s}))
                if(root.section===1) {
                    if (root.themeEditor.snapshot && root.matches(root.indicatorSpec.label+" "+root.indicatorSpec.description)) fields.unshift({type:"themeIndicator"})
                    if(root.matches("Default layout")) fields.unshift({type:"layout"})
                    for (const screen of Quickshell.screens)
                        if(root.matches(screen.name+" display monitor")) fields.push({type:"info",label:screen.name,value:screen.width+" × "+screen.height})
                }
                return fields
            }
            if(root.section===3) return service.snapshot.bindings.filter(e=>root.matches(e.label+" "+e.key+" "+e.category)).map(e=>({type:"binding",entry:e}))
            if(root.section===2) return Object.keys(service.snapshot.roles).filter(k=>root.matches(k+" "+service.snapshot.roles[k])).map(k=>({type:"info",label:k.replace("_"," "),value:service.snapshot.roles[k]+(service.snapshot.roleOptions[k]?.length>1?"":" · no alternative module")}))
            return Object.keys(service.snapshot.systemInfo).filter(k=>root.matches(k+" "+service.snapshot.systemInfo[k])).map(k=>({type:"info",label:k,value:service.snapshot.systemInfo[k]}))
        }
        delegate: Loader {
            id: delegateLoader
            required property var modelData
            width: ListView.view.width
            sourceComponent: modelData.type==="themeIndicator" ? indicatorComponent : modelData.type==="field" ? fieldComponent : modelData.type==="layout" ? layoutComponent : modelData.type==="binding" ? shortcutComponent : infoComponent
            Component {
                id: fieldComponent
                SettingField {
                    id: fieldDelegate
                    onPickerHoveredChanged: { if (pickerHovered) list.lockedPicker=fieldDelegate; else if (list.lockedPicker===fieldDelegate) list.lockedPicker=null }
                    Component.onDestruction: if (list.lockedPicker===fieldDelegate) list.lockedPicker=null
                    width: delegateLoader.width
                    profile: root.profile
                    spec: Object.assign({}, delegateLoader.modelData.spec, {label:delegateLoader.modelData.spec.label+" · Global"})
                    original: spec.default
                    current: root.fieldValue(spec)
                    edited: root.hasDraft(spec.key)
                    overridden: Object.prototype.hasOwnProperty.call(root.service.snapshot.source,spec.key)
                    availableChoices: spec.choices ?? []
                    enabled: !root.service.busy
                    onValueEdited: (value,kind)=>root.service.fieldEdit(spec.key,value)
                    onResetRequested: root.service.fieldEdit(spec.key,null)
                }
            }
            Component {
                id: indicatorComponent
                SettingField {
                    id: indicatorField
                    onPickerHoveredChanged: { if (pickerHovered) list.lockedPicker=indicatorField; else if (list.lockedPicker===indicatorField) list.lockedPicker=null }
                    Component.onDestruction: if (list.lockedPicker===indicatorField) list.lockedPicker=null
                    width: delegateLoader.width
                    profile: root.profile
                    spec: Object.assign({}, root.indicatorSpec, {label:root.indicatorSpec.label+" · "+root.themeEditor.snapshot.appearance.name})
                    original: root.themeEditor.resolvedPreview?.panel?.workspaceAppearance ?? root.themeEditor.snapshot.appearance.panel.workspaceAppearance
                    current: root.indicatorDraft ? root.indicatorDraft.value : root.themeEditor.snapshot.appearance.panel.workspaceAppearance
                    availableChoices: spec.choices
                    edited: !!root.indicatorDraft
                    overridden: root.themeEditor.snapshot.source.panel?.workspaceAppearance !== undefined
                    enabled: !root.service.busy && !root.themeEditor.busy
                    onValueEdited: (value,kind)=>root.themeEditor.change("panel","workspaceAppearance","",value,kind)
                    onResetRequested: root.themeEditor.change("panel","workspaceAppearance","",null,"choice")
                }
            }
            Component {
                id: layoutComponent
                SettingField {
                    id: layoutDelegate
                    onPickerHoveredChanged: { if (pickerHovered) list.lockedPicker=layoutDelegate; else if (list.lockedPicker===layoutDelegate) list.lockedPicker=null }
                    Component.onDestruction: if (list.lockedPicker===layoutDelegate) list.lockedPicker=null
                    width: delegateLoader.width
                    profile: root.profile
                    spec: ({key:"defaultLayout",label:"Default layout",kind:"choice",control:"select",description:"First layout in the configured workspace layout cycle"})
                    current: root.service.defaultLayout || root.service.snapshot.layouts[0]
                    original: root.service.snapshot.layouts[0]
                    availableChoices: ["dwindle","master","scrolling"]
                    edited: root.service.defaultLayout!==""
                    onValueEdited: (value,kind)=>root.service.setLayout(value)
                    onResetRequested: root.service.setLayout("")
                }
            }
            Component {
                id: shortcutComponent
                ShortcutField {
                    width: delegateLoader.width
                    profile: root.profile
                    entry: delegateLoader.modelData.entry
                    value: root.service.bindings[entry.id] ?? entry.key
                    changed: value!==entry.key
                    enabled: !root.service.busy
                    onEdited: value=>root.service.bindingEdit(entry.id,value)
                }
            }
            Component {
                id: infoComponent
                Rectangle {
                    width: delegateLoader.width
                    height: line.implicitHeight+root.tokens.padding*2
                    radius: root.tokens.radius
                    color: root.colors.surface
                    RowLayout {
                        id: line
                        anchors.fill: parent
                        anchors.margins: root.tokens.padding
                        UI.DesktopText { Layout.fillWidth: true; Layout.minimumWidth: 0; text: delegateLoader.modelData.label; color: root.colors.textMuted; font.family: root.tokens.fontFamily; font.pixelSize: root.tokens.terminalFontSize; wrapMode: Text.Wrap }
                        UI.DesktopText { Layout.fillWidth: true; Layout.minimumWidth: 0; text: delegateLoader.modelData.value; color: root.colors.text; font.family: root.tokens.fontFamily; font.pixelSize: root.tokens.terminalFontSize; horizontalAlignment: Text.AlignRight; wrapMode: Text.Wrap }
                    }
                }
            }
        }
    }
    ListView {
        visible: !!service.diffRows
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumHeight: 0
        clip: true
        model: service.diffRows || []
        spacing: root.gap
        delegate: UI.DesktopText {
            required property var modelData
            width: ListView.view.width
            text: modelData.label+": "+JSON.stringify(modelData.before)+" → "+JSON.stringify(modelData.after)
            color: root.colors.text
            font.family: root.tokens.fontFamily
            font.pixelSize: root.tokens.terminalFontSize
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
    UI.DesktopText {
        visible: service.error!=="" || service.busy || !service.validDraft || !!service.diffRows
        Layout.fillWidth: true
        text: service.error || (service.busy?"Working…":!service.validDraft?"Correct invalid values":service.diffRows?"Source change review · Apply reloads the desktop":"")
        color: service.error ? root.colors.red : root.colors.textMuted
        font.family: root.tokens.fontFamily
        font.pixelSize: root.tokens.terminalFontSize
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    RowLayout {
        id: footer
        Layout.fillWidth: true
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text:"Cancel edits"; enabled: (service.dirty || !!root.indicatorDraft) && !service.busy && !root.themeEditor.processing; onClicked: { service.clear(); root.themeEditor.removeChange("panel","workspaceAppearance","") } }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text:"Review changes"; enabled: (service.dirty || !!root.indicatorDraft) && !service.busy; onClicked: root.applyRequested() }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text:"Apply"; enabled: (service.dirty || !!root.indicatorDraft) && service.validDraft && root.themeEditor.validDraft && !service.busy && !root.themeEditor.processing; onClicked: root.applyRequested() }
    }
}
