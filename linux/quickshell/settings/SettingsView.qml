import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../components" as UI

// Stage 11A: one settings shell, reading the same resolved configuration
// as the desktop. Editors added in later slices must write source profiles.
Rectangle {
    id: root
    signal dismissed()
    signal themeRequested()
    required property int section
    signal sectionRequested(int index)
    readonly property var categories: ["Appearance", "Display & workspaces", "Applications", "Shortcuts"]
    readonly property var profile: Settings.appearance.components.settings || Settings.componentStyle("island")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int pad: Math.max(1, tokens.padding)
    readonly property int gap: Math.max(2, Math.round(pad / 2))
    readonly property int controlHeight: Math.round(tokens.terminalFontSize * 1.5 + pad * 2)
    implicitWidth: Math.round(tokens.terminalFontSize * 64)
    implicitHeight: Math.round(tokens.terminalFontSize * 44)
    readonly property real opacityValue: Settings.appearance.components.settings || Settings.appearance.components.island ? tokens.backgroundOpacity : Settings.panel.opacity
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
        const a = Settings.appearance
        if (section === 0) return [
            ["Active theme", a.name], ["Palette mode", a.paletteMode],
            ["Wallpaper", a.wallpaperId], ["Accent", a.colors.accent],
            ["Font", a.style.fontFamily],
            ["Settings opacity", Math.round(opacityValue * 100) + "%"],
            ["Window rounding", a.style.windowRadius + " px"],
            ["Inner / outer gaps", a.style.gapInner + " / " + a.style.gapOuter + " px"]
        ]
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
            spacing: root.pad
            ColumnLayout {
                Layout.preferredWidth: Math.min(root.width * 0.34, root.tokens.terminalFontSize * 17)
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
                UI.DesktopText {
                    Layout.fillWidth: true
                    text: root.categories[root.section]
                    color: root.colors.text
                    font.family: root.tokens.fontFamily
                    font.pointSize: root.tokens.terminalFontSize
                    font.bold: true
                }
                UI.DesktopText {
                    Layout.fillWidth: true
                    text: root.section === 3 ? "Configured bindings · reserved shortcuts are included" : "Current resolved configuration"
                    color: root.colors.textMuted
                    font.family: root.tokens.fontFamily
                    font.pointSize: root.tokens.terminalFontSize
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                ListView {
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
                UI.Button {
                    visible: root.section === 0
                    Layout.fillWidth: true
                    appearance: root.profile
                    text: "Open theme selector"
                    onClicked: root.themeRequested()
                }
            }
        }
    }
    Shortcut { sequence: "Escape"; onActivated: root.dismissed() }
}
