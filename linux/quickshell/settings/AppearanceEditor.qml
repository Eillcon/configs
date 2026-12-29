import QtQuick
import QtQuick.Layouts
import "../core"
import "../components" as UI

ColumnLayout {
    id: root
    required property var editor
    required property var profile
    signal themeRequested()
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int gap: Math.max(2, Math.round(tokens.padding / 2))
    property int category: 0
    property string selectedScope: ""
    readonly property var groups: ["style", "colors", "panel", "preset"]
    readonly property string groupName: groups[category]
    readonly property var componentOptions: [""].concat(editor.snapshot?.components ?? [])
    readonly property var labels: ({
        style: ["backgroundOpacity","windowOpacity","inactiveWindowOpacity","blurEnabled","blurSize","blurPasses","radius","windowRadius","borderWidth","padding","gapInner","gapOuter","fontFamily","fontMono","terminalFontSize","animationMs","shadowEnabled","cursorSize","cursorTheme","iconTheme"],
        colors: ["accent","accentHover","accentText","background","surface","surfaceHover","border","text","textMuted","red","green","yellow","blue"],
        panel: ["opacity","height","spacing","sideMargin","islandWidth","notchRadius","clockFontPixels","dateFontPixels","workspaceDot","sideTopInset","workspaceActiveWidth","workspaceSpacing","workspacePadding","trayPadding","clockFormat","dateFormat"],
        preset: ["preset"]
    })
    readonly property var appearance: editor.snapshot?.appearance
    onCategoryChanged: if (scopeMenu) scopeMenu.visible = false
    function humanize(value) {
        const s = value.replace(/([a-z])([A-Z])/g, "$1 $2")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }
    function scope() { return category === 0 || category === 1 ? selectedScope : "" }
    function resolved(key) {
        if (!appearance) return ""
        if (groupName === "preset") return editor.snapshot.source.preset || "minimal"
        const scopeName = scope()
        const section = scopeName ? (appearance.components[scopeName] || appearance)[groupName] : appearance[groupName]
        return section?.[key]
    }
    function raw(key) {
        if (!editor.snapshot) return undefined
        if (groupName === "preset") return editor.snapshot.source.preset
        const parent = scope() ? editor.snapshot.source.components?.[scope()] : editor.snapshot.source
        return parent?.[groupName]?.[key]
    }
    function value(key) {
        const draft = editor.pending(groupName, key, scope())
        return draft ? draft.value : resolved(key)
    }
    function change(key, text, kind) {
        editor.change(groupName, key, scope(), text, kind)
    }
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
        UI.Button {
            appearance: root.profile
            text: "Themes"
            enabled: !editor.busy
            onClicked: root.themeRequested()
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: root.gap
        Repeater {
            model: ["Style", "Colours", "Panel", "Preset"]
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
        visible: root.category <= 1
        UI.DesktopText { text: "Scope"; color: root.colors.textMuted }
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
        visible: root.category === 1 && root.appearance?.paletteMode === "wallpaper"
        Layout.fillWidth: true
        text: "Wallpaper mode derives base colours; fixed colour edits are saved for fixed mode."
        color: root.colors.textMuted
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
    }
    ListView {
        id: fields
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: root.gap
        boundsBehavior: Flickable.StopAtBounds
        model: editor.snapshot ? root.labels[root.groupName] : []
        delegate: Rectangle {
            id: field
            required property string modelData
            readonly property string key: modelData
            readonly property var original: root.resolved(key)
            readonly property var current: root.value(key)
            readonly property string kind: typeof original
            width: ListView.view.width
            height: Math.max(root.tokens.terminalFontSize * 4, content.implicitHeight + root.gap * 2)
            radius: root.tokens.radius
            color: root.colors.surface
            RowLayout {
                id: content
                anchors.fill: parent
                anchors.margins: root.gap
                spacing: root.gap
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    UI.DesktopText {
                        Layout.fillWidth: true
                        text: root.humanize(field.key)
                        color: root.colors.text
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    UI.DesktopText {
                        Layout.fillWidth: true
                        text: editor.pending(root.groupName, field.key, root.scope())?.value === null ? "Inherit on apply"
                              : editor.pending(root.groupName, field.key, root.scope()) ? "Edited"
                              : root.raw(field.key) === undefined ? "Inherited" : "Override"
                        color: root.colors.textMuted
                        font.pixelSize: root.tokens.terminalFontSize
                    }
                }
                Rectangle {
                    visible: root.groupName === "colors"
                    width: root.tokens.terminalFontSize * 2
                    height: width
                    radius: root.tokens.radius
                    color: /^#[0-9a-fA-F]{6}$/.test(String(field.current)) ? field.current : root.colors.surface
                    border.width: root.tokens.borderWidth
                    border.color: root.colors.border
                }
                UI.Button {
                    visible: field.kind === "boolean"
                    Layout.preferredWidth: root.tokens.terminalFontSize * 7
                    appearance: root.profile
                    text: field.current === null ? "Inherit" : field.current ? "On" : "Off"
                    checked: field.current === true
                    enabled: !editor.busy
                    onClicked: root.change(field.key, !(field.current ?? field.original), "boolean")
                }
                UI.Input {
                    appearance: root.profile
                    visible: field.kind !== "boolean" && root.groupName !== "preset"
                    Layout.preferredWidth: root.groupName === "colors" ? root.tokens.terminalFontSize * 8 : fields.width * 0.37
                    Layout.minimumWidth: 0
                    enabled: !editor.busy
                    text: field.current === null ? "" : String(field.current ?? "")
                    placeholderText: field.current === null ? "Inherit" : ""
                    onTextEdited: root.change(field.key, text, field.kind)
                }
                UI.Button {
                    visible: root.groupName === "preset"
                    appearance: root.profile
                    text: String(field.current ?? "minimal")
                    enabled: !editor.busy
                    onClicked: {
                        const presets = editor.snapshot.presets
                        if (presets.length) root.change("preset", presets[(presets.indexOf(field.current) + 1) % presets.length], "string")
                    }
                }
                UI.Button {
                    appearance: root.profile
                    text: "Reset"
                    enabled: !editor.busy && (root.raw(field.key) !== undefined || !!editor.pending(root.groupName, field.key, root.scope()))
                    onClicked: editor.change(root.groupName, field.key, root.scope(), null)
                }
            }
        }
        onModelChanged: positionViewAtBeginning()
    }
    UI.DesktopText {
        visible: editor.error !== "" || editor.message !== "" || editor.busy
        Layout.fillWidth: true
        text: editor.busy ? "Working…" : editor.error || editor.message
        color: editor.error ? root.colors.red : root.colors.textMuted
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: root.gap
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: "Cancel edits"; enabled: editor.dirty && !editor.busy; onClicked: editor.cancel() }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: "Preview"; enabled: editor.dirty && !editor.busy; onClicked: editor.request("preview") }
        UI.Button { Layout.fillWidth: true; appearance: root.profile; text: "Apply"; enabled: editor.dirty && !editor.busy; onClicked: editor.request("save") }
    }
}
