import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "../core"
import "SettingsSafety.js" as Safety
import "../components" as UI

// Stage 11A: one settings shell, reading the same resolved configuration
// as the desktop. Editors added in later slices must write source profiles.
Rectangle {
    id: root
    signal dismissed()
    signal accepted(var appearance, bool closeAfter)
    property bool closeAfterConfirm: false
    signal discarded()
    signal selectTheme(string id)
    function navigation() { return {section:section,query:query,pinned:pinned,search:searchResultsOpen,appearance:appearanceEditor.navigation()} }
    function restoreNavigation(n) { sectionRequested(n.section ?? 0); query=n.query ?? ""; pinned=!!n.pinned; searchResultsOpen=!!n.search; appearanceEditor.restoreNavigation(n.appearance ?? {}) }
    function testEditTarget(kind) { appearanceEditor.selectEditTarget(kind) }
    property bool confirming: false
    property bool reviewing: false
    property real revealProgress: 1
    property bool attached: false
    function stepProfile(direction) { return appearanceEditor.stepProfile(direction) }
    readonly property var focusedControl: root.Window.window?.activeFocusItem
    readonly property bool editingField: !!focusedControl && (focusedControl.cursorPosition !== undefined || (focusedControl.from !== undefined && focusedControl.to !== undefined))
    readonly property bool canStepProfiles: section===0 && !searchResultsOpen && !reviewing && !confirming && !applying && !editingField && appearanceEditor.canStepProfiles
    readonly property var actionStatus: ({dirty:dirty,accent:colors.accent,accentHover:colors.accentHover,apply:applyButton.fillColor.toString(),clear:clearButton.fillColor.toString(),accented:applyButton.accented && clearButton.accented})
    function clearChanges() {
        if (busy || !dirty) return
        reviewing=false
        editor.cancel()
        desktopEditor.clear()
        applyError=""
    }
    Shortcut { sequence:"Left"; enabled:root.canStepProfiles; onActivated:root.stepProfile(-1) }
    Shortcut { sequence:"Right"; enabled:root.canStepProfiles; onActivated:root.stepProfile(1) }
    property string applyError: ""
    readonly property bool dirty: editor.dirty || desktopEditor.dirty
    readonly property bool operationsBusy: editor.processing || desktopEditor.busy
    property bool applyQueued: false
    readonly property bool applying: applyQueued || transaction.running
    readonly property bool busy: operationsBusy || applying
    onOperationsBusyChanged: if (!operationsBusy && applyQueued) Qt.callLater(startApply)
    readonly property var pendingRows: {
        const rows = []
        const show = v => v === null ? "Inherit" : v === undefined ? "Default" : String(v)
        for (const e of Object.values(editor.changes)) {
            const spec=Settings.settingsMetadata[e.group]?.find(f=>f.key===e.key)
            rows.push({label:editor.targetLabel(e.target) + (e.component ? " / " + e.component : "") + " / " + (spec?.label ?? e.key),before:show(editor.before(e)),after:show(e.value)})
        }
        for (const key in desktopEditor.fields) {
            const spec=Settings.desktopMetadata.find(f=>f.key===key)
            const v=desktopEditor.fields[key]
            rows.push({label:"Global / " + (spec?.label ?? key),before:show(desktopEditor.snapshot?.values?.[key]),after:show(v===null ? spec?.default : v)})
        }
        for (const key in desktopEditor.bindings) {
            const entry=desktopEditor.snapshot?.bindings?.find(e=>e.id===key)
            rows.push({label:"Global / " + (entry?.label ?? key),before:show(entry?.key),after:show(desktopEditor.bindings[key])})
        }
        if (desktopEditor.defaultLayout) rows.push({label:"Global / Default layout",before:show(desktopEditor.snapshot?.layouts?.[0]),after:desktopEditor.defaultLayout})
        return rows
    }
    function requestClose() {
        if (applying) return false
        if (dirty) { closeAfterConfirm=true; confirming=true; return false }
        return !busy
    }
    function applyAll(closeAfter) {
        if (applying || !dirty || !editor.validDraft || !desktopEditor.validDraft) return
        closeAfterConfirm=!!closeAfter
        editor.pausePreview()
        applyError=""
        applyQueued=true
        if (!operationsBusy) startApply()
    }
    function startApply() {
        if (!applyQueued || operationsBusy) return
        if (!dirty || !editor.validDraft || !desktopEditor.validDraft) { applyQueued=false; return }
        const request={}
        if (editor.dirty) request.appearance=editor.draftRequest()
        if (desktopEditor.dirty) request.desktop=desktopEditor.draftRequest()
        if (Quickshell.env("CONFIGS_SHELL_TEST")==="1") {
            applyQueued=false
            editor.accept(Settings.appearance)
            desktopEditor.clear()
            confirming=false
            reviewing=false
            accepted(Settings.appearance,closeAfterConfirm)
            return
        }
        transaction.command=["python3",Quickshell.env("HOME")+"/configs/linux/settings/transaction.py",JSON.stringify(request)]
        transaction.running=true
        applyQueued=false
    }
    Process {
        id: transaction
        stdout: StdioCollector { id: transactionOutput }
        stderr: StdioCollector { id: transactionError }
        onExited: code => {
            let result
            try { result=JSON.parse(transactionOutput.text.trim().split("\n").pop()) }
            catch(e) { root.applyError=transactionError.text || "Settings transaction failed"; root.editor.resumePreview(); return }
            if (code!==0 || result.error) { root.applyError=result.error || "Settings transaction failed"; root.editor.resumePreview(); return }
            const nav=root.navigation()
            root.editor.accept(result.appearance,result.appearanceSnapshot)
            root.desktopEditor.clear()
            const closeAfter=root.closeAfterConfirm
            root.confirming=false
            root.reviewing=false
            if (!closeAfter) root.restoreNavigation(nav)
            root.accepted(result.appearance,closeAfter)
        }
    }
    required property var editor
    required property var desktopEditor
    required property int section
    signal sectionRequested(int index)
    readonly property var categories: ["Appearance", "Display & workspaces", "Applications", "Shortcuts", "Input", "System information", "Audio"]
    property string query: ""
    property bool pinned: false
    property bool searchResultsOpen: false
    readonly property var searchResults: {
        if (!query.trim()) return []
        const q = query.toLowerCase().trim()
        const matches = text => String(text).toLowerCase().includes(q)
        const result = []
        const groups = ["style","colors","panel","preset","wallpaper"]
        for (let i=0; i<groups.length; i++) {
            for (const field of Settings.settingsMetadata[groups[i]])
                if (matches(field.label+" "+field.description+" "+field.key))
                    result.push({label:field.label, section:0, group:i})
        }
        for (const field of Settings.desktopMetadata) {
            const input = ["keyboardLayout","repeatDelay","repeatRate","pointerSensitivity","accelProfile","naturalScroll"].includes(field.key)
            if (matches(field.label+" "+field.description))
                result.push({label:field.label, section:input?4:1})
        }
        if (matches("Default layout")) result.push({label:"Default layout", section:1})
        for (const entry of desktopEditor.snapshot?.bindings ?? [])
            if (matches(entry.label+" "+entry.key+" "+entry.category))
                result.push({label:entry.label, section:3})
        for (const role in desktopEditor.snapshot?.roles ?? {})
            if (matches(role+" "+desktopEditor.snapshot.roles[role])) result.push({label:humanize(role),section:2})
        for (const key in desktopEditor.snapshot?.systemInfo ?? {})
            if (matches(key+" "+desktopEditor.snapshot.systemInfo[key])) result.push({label:key,section:5})
        if (matches("Audio volume microphone output input mute application mixer")) result.push({label:"Audio devices and mixer",section:6})
        return result
    }
    property real availableWidth: 800
    property real availableHeight: 600
    readonly property var profile: Safety.safeProfile(Settings.appearance, editor.originalAppearance, availableWidth, availableHeight)
    readonly property var recoveryStatus: ({padding:pad, fontSize:tokens.terminalFontSize, sidebar:sidebarWidth, footerFits:confirming || (actions.y >= 0 && actions.y+actions.height <= actions.parent.height+1 && actions.width<=actions.parent.width+1)})
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int pad: Math.max(1, tokens.padding)
    readonly property int gap: Math.max(2, Math.round(pad / 2))
    readonly property real sidebarWidth: Math.min(width * 0.32, tokens.terminalFontSize * 17)
    readonly property int controlHeight: Math.round(tokens.terminalFontSize * 1.5 + pad * 2)
    // Shrink the actual layer surface, not just its contents, on confirmation.
    implicitWidth: Math.round(tokens.terminalFontSize * (confirming ? 36 : 108))
    implicitHeight: confirming ? confirmationLayout.implicitHeight + 2*pad : Math.round(availableHeight*0.92)
    readonly property real opacityValue: Settings.panelStyleOverride("settings","backgroundOpacity","opacity") || Settings.panelStyleOverride("island","backgroundOpacity","opacity") ? tokens.backgroundOpacity : Settings.panel.opacity
    readonly property color surfaceColor: Qt.alpha(colors.background,opacityValue)
    color: attached ? "transparent" : surfaceColor
    radius: tokens.radius
    border.width: attached ? 0 : tokens.borderWidth
    border.color: colors.border
    clip: true
    Behavior on color { ColorAnimation { duration: tokens.animationMs } }

    function humanize(value) {
        return value.replace(/_/g, " ").replace(/([a-z])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase())
    }

    ColumnLayout {
        visible: !root.confirming
        opacity: Math.min(1,Math.max(0,(root.revealProgress-0.55)/0.45))
        enabled: !root.confirming && root.revealProgress>=0.99
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: root.gap
        RowLayout {
            Layout.fillWidth: true
            spacing: root.gap
            UI.DesktopText {
                Layout.fillWidth: true
                text: "Settings"
                color: root.colors.text
                font.family: root.tokens.fontFamily
                font.pixelSize: Math.round(root.tokens.terminalFontSize * 1.4)
                font.bold: true
            }
            UI.Button {
                id: pinButton
                appearance: root.profile
                text: root.pinned ? "󰐃" : "󰐄"
                accented: root.pinned
                Accessible.name: root.pinned ? "Unpin settings" : "Pin settings"
                Accessible.description: "Keep settings open when clicking outside"
                Layout.preferredWidth: implicitHeight
                contentItem: UI.DesktopText {
                    text: pinButton.text
                    font.family: root.tokens.fontMono
                    font.pixelSize: Math.round(root.tokens.terminalFontSize * 1.3)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: pinButton.labelColor
                }
                onClicked: root.pinned = !root.pinned
            }
        }
        RowLayout {
            Layout.fillWidth: true
            UI.Input { Layout.fillWidth: true; appearance: root.profile; placeholderText: "Search settings"; text: root.query; onTextEdited: { root.query=text; root.reviewing=false; root.searchResultsOpen=!!text.trim() } }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(1, root.tokens.borderWidth)
            color: root.colors.border
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            spacing: root.pad
            ColumnLayout {
                Layout.minimumWidth: root.sidebarWidth
                Layout.preferredWidth: root.sidebarWidth
                Layout.maximumWidth: root.sidebarWidth
                Layout.alignment: Qt.AlignTop
                spacing: root.gap
                Repeater {
                    model: root.categories
                    UI.Button {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        appearance: root.profile
                        alignment: Qt.AlignLeft
                        text: modelData
                        checkable: true
                        autoExclusive: true
                        checked: root.section === index
                        onClicked: { root.reviewing=false; root.searchResultsOpen=false; root.query=""; root.sectionRequested(index) }
                    }
                }
                Item { Layout.fillHeight: true }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: root.gap
                AppearanceEditor {
                    id: appearanceEditor
                    Layout.minimumHeight: 0
                    visible: root.section === 0 && !root.searchResultsOpen && !root.reviewing
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    enabled: !root.applying
                    editor: root.editor
                    catalogBlocked: root.desktopEditor.dirty
                    profile: root.profile
                    query: root.query
                    onSelectTheme: id => root.selectTheme(id)
                }
                ListView {
                    visible: root.searchResultsOpen && !root.reviewing
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    clip: true
                    spacing: root.gap
                    model: root.searchResults
                    delegate: UI.Button {
                        required property var modelData
                        width: ListView.view.width
                        appearance: root.profile
                        text: modelData.label + " · " + root.categories[modelData.section]
                        alignment: Qt.AlignLeft
                        onClicked: {
                            root.sectionRequested(modelData.section)
                            if (modelData.section===0) { appearanceEditor.category=modelData.group; if (modelData.group===3) appearanceEditor.editTarget="theme" }
                            root.searchResultsOpen=false
                        }
                    }
                    UI.DesktopText {
                        anchors.centerIn: parent
                        visible: parent.count===0
                        color: root.colors.textMuted
                        font.family: root.tokens.fontFamily
                        font.pixelSize: root.tokens.terminalFontSize
                        text: "No matching settings"
                    }
                }
                DesktopEditor {
                    id: behaviorEditor
                    visible: root.section !== 0 && root.section !== 6 && !root.searchResultsOpen && !root.reviewing
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    enabled: !root.applying
                    profile: root.profile
                    service: root.desktopEditor
                    themeEditor: root.editor
                    section: root.section
                    query: root.query
                }
                Loader {
                    visible: root.section===6 && !root.searchResultsOpen && !root.reviewing
                    active: visible
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    sourceComponent: AudioSettings { profile: root.profile }
                }

                ListView {
                    visible:root.reviewing
                    Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:0
                    clip:true; spacing:root.gap
                    model:root.pendingRows
                    delegate:UI.DesktopText {
                        required property var modelData
                        width:ListView.view.width
                        text:modelData.label+"\n"+modelData.before+" → "+modelData.after
                        font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
                        color:root.colors.text; wrapMode:Text.Wrap; elide:Text.ElideNone
                    }
                }
                UI.DesktopText {
                    Layout.fillWidth:true
                    visible:root.applying || !!root.applyError
                    text:root.applying ? "Applying changes…" : root.applyError
                    color:root.applyError ? root.colors.red : root.colors.textMuted
                    font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
                    wrapMode:Text.Wrap; elide:Text.ElideNone
                }
                RowLayout {
                    id:actions
                    Layout.fillWidth:true
                    spacing:root.gap
                    UI.Button {
                        id:clearButton
                        Layout.fillWidth:true; appearance:root.profile; text:"Clear changes"
                        accented:root.dirty; enabled:root.dirty && !root.busy
                        onClicked:root.clearChanges()
                    }
                    UI.Button {
                        Layout.fillWidth:true; appearance:root.profile; text:root.reviewing ? "Back" : "Review"
                        enabled:root.dirty && !root.applying
                        onClicked:root.reviewing=!root.reviewing
                    }
                    UI.Button {
                        id:applyButton
                        Layout.fillWidth:true; appearance:root.profile; text:"Apply"
                        accented:root.dirty; enabled:root.dirty && !root.applying && root.editor.validDraft && root.desktopEditor.validDraft
                        onClicked:root.applyAll(false)
                    }
                }

            }
        }
    }
    ColumnLayout {
        id: confirmationLayout
        visible: root.confirming
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: root.gap
        UI.DesktopText {
            Layout.fillWidth: true
            text: root.dirty ? "Unsaved changes" : "Settings operation in progress"
            color: root.colors.text; font.family: root.tokens.fontFamily
            font.pixelSize: root.tokens.terminalFontSize*1.4; font.bold: true
        }
        ListView {
            id: pendingList
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0
            Layout.preferredHeight: Math.min(root.availableHeight * 0.32,
                Math.max(root.tokens.terminalFontSize * 2, contentHeight))
            boundsBehavior: Flickable.StopAtBounds
            model: root.pendingRows; clip: true; spacing: root.gap
            delegate: UI.DesktopText {
                required property var modelData
                width: ListView.view.width
                text: modelData.label + "\n" + modelData.before + " → " + modelData.after
                font.family: root.tokens.fontFamily; font.pixelSize: root.tokens.terminalFontSize
                color: root.colors.text; wrapMode: Text.Wrap; elide: Text.ElideNone
            }
            Rectangle {
                parent: pendingList
                visible: pendingList.contentHeight > pendingList.height
                anchors.right: parent.right
                width: Math.max(2, root.tokens.borderWidth)
                height: Math.max(8, pendingList.height * pendingList.visibleArea.heightRatio)
                y: pendingList.height * pendingList.visibleArea.yPosition
                radius: width / 2
                color: root.colors.textMuted
            }
        }
        UI.DesktopText {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.applyError || (root.applying ? "Applying changes…" : root.operationsBusy ? "Preview in progress" : !root.editor.validDraft || !root.desktopEditor.validDraft ? "Correct invalid values before applying." : "")
            color: root.colors.red; font.family: root.tokens.fontFamily; font.pixelSize: root.tokens.terminalFontSize
            wrapMode: Text.Wrap; elide: Text.ElideNone
        }
        RowLayout {
            Layout.fillWidth: true
            UI.Button { Layout.fillWidth: true; appearance: root.profile; text:"Keep editing"; enabled: !root.applying; onClicked: { root.confirming=false; root.closeAfterConfirm=false } }
            UI.Button {
                Layout.fillWidth: true; appearance: root.profile; text:"Discard"
                accented:root.dirty
                enabled: !root.busy
                onClicked: root.discarded()
            }
            UI.Button {
                Layout.fillWidth: true; appearance: root.profile; text:"Apply"
                accented:root.dirty
                enabled: root.dirty && !root.applying && root.editor.validDraft && root.desktopEditor.validDraft
                onClicked: root.applyAll(true)
            }
        }
    }
    Shortcut { sequence: "Escape"; onActivated: root.dismissed() }
}
