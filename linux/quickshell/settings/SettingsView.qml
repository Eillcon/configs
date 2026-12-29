import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "SettingsSafety.js" as Safety
import "../components" as UI

// Stage 11A: one settings shell, reading the same resolved configuration
// as the desktop. Editors added in later slices must write source profiles.
Rectangle {
    id: root
    signal dismissed()
    signal themeRequested()
    required property var editor
    required property int section
    signal sectionRequested(int index)
    readonly property var categories: ["Appearance", "Display & workspaces", "Applications", "Shortcuts"]
    property real availableWidth: 800
    property real availableHeight: 600
    readonly property var profile: Safety.safeProfile(Settings.appearance, editor.originalAppearance, availableWidth, availableHeight)
    readonly property var recoveryStatus: ({padding:pad, fontSize:tokens.terminalFontSize, sidebar:sidebarWidth, footerFits:appearanceEditor.footerFits})
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int pad: Math.max(1, tokens.padding)
    readonly property int gap: Math.max(2, Math.round(pad / 2))
    readonly property real sidebarWidth: Math.min(width * 0.32, tokens.terminalFontSize * 17)
    readonly property int controlHeight: Math.round(tokens.terminalFontSize * 1.5 + pad * 2)
    implicitWidth: Math.round(tokens.terminalFontSize * 78)
    implicitHeight: Math.round(tokens.terminalFontSize * 55)
    readonly property real opacityValue: Math.max(0.60, Settings.appearance.components.settings || Settings.appearance.components.island ? tokens.backgroundOpacity : Settings.panel.opacity)
    color: Qt.alpha(colors.background, opacityValue)
    radius: tokens.radius
    border.width: tokens.borderWidth
    border.color: colors.border
    clip: true
    Behavior on color { ColorAnimation { duration: tokens.animationMs } }

    function humanize(value) {
        return value.replace(/_/g, " ").replace(/([a-z])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase())
    }

    readonly property var rows: {
        if (section === 0) return []
        if (section === 1) {
            const outputRows = Array.from(Quickshell.screens).map(s => [s.name, s.width + " × " + s.height])
            return [["Machine profile", Settings.profile],
                ["Workspaces", String(Object.keys(Settings.shortcuts.native).filter(k => /^workspace_[0-9]+$/.test(k)).length)]].concat(outputRows)
        }
        if (section === 2) return Object.keys(Settings.roles).map(role =>
            [humanize(role), String(Settings.roles[role])])
        return Object.keys(Settings.shortcuts.native).filter(k => Settings.shortcuts.native[k].key).map(k =>
            [humanize(k), Settings.shortcuts.native[k].key]).concat(
            Settings.shortcuts.shortcuts.filter(e => e.key).map(e => [humanize(e.action), e.key]))
    }

    ColumnLayout {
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
                appearance: root.profile
                text: "Close"
                onClicked: root.dismissed()
            }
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
                        onClicked: root.sectionRequested(index)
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
                    visible: root.section === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    editor: root.editor
                    profile: root.profile
                    onThemeRequested: root.themeRequested()
                }
                UI.DesktopText {
                    visible: root.section !== 0
                    Layout.fillWidth: true
                    text: root.categories[root.section]
                    color: root.colors.text
                    font.family: root.tokens.fontFamily
                    font.pointSize: root.tokens.terminalFontSize
                    font.bold: true
                }
                UI.DesktopText {
                    Layout.fillWidth: true
                    visible: root.section !== 0
                    text: root.section === 3 ? "Configured bindings · reserved shortcuts are included" : "Current resolved configuration"
                    color: root.colors.textMuted
                    font.family: root.tokens.fontFamily
                    font.pointSize: root.tokens.terminalFontSize
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                ListView {
                    visible: root.section !== 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: root.gap
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.rows
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: Math.max(root.controlHeight, row.implicitHeight + root.pad * 2)
                        radius: root.tokens.radius
                        color: root.colors.surface
                        RowLayout {
                            id: row
                            anchors.fill: parent
                            anchors.margins: root.pad
                            spacing: root.gap
                            UI.DesktopText {
                                Layout.preferredWidth: row.width * 0.43
                                text: modelData[0]
                                color: root.colors.textMuted
                                font.family: root.tokens.fontFamily
                                font.pointSize: root.tokens.terminalFontSize
                                wrapMode: Text.Wrap
                                elide: Text.ElideNone
                            }
                            UI.DesktopText {
                                Layout.fillWidth: true
                                text: String(modelData[1])
                                color: root.colors.text
                                font.family: root.tokens.fontFamily
                                font.pointSize: root.tokens.terminalFontSize
                                horizontalAlignment: Text.AlignRight
                                wrapMode: Text.WrapAnywhere
                                elide: Text.ElideNone
                            }
                        }
                    }
                }

            }
        }
    }
    Shortcut { sequence: "Escape"; onActivated: root.dismissed() }
}
