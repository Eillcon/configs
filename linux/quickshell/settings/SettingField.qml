import QtQuick
import QtQuick.Layouts
import "../components" as UI
import "SettingsSafety.js" as Safety

Rectangle {
    id: root
    required property var spec
    required property var profile
    property var original
    property var current
    property bool overridden: false
    property bool edited: false
    property var availableChoices: []
    signal valueEdited(var value, string kind)
    signal resetRequested()
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int gap: Math.max(2, Math.round(tokens.padding / 2))
    readonly property bool numeric: spec.kind === "integer" || spec.kind === "decimal"
    readonly property bool valid: Safety.validValue(spec, current)
    height: content.implicitHeight + gap * 2
    radius: tokens.radius
    color: colors.surface
    function label(key) {
        return (key.charAt(0).toUpperCase() + key.slice(1)).replace(/([a-z])([A-Z])/g, "$1 $2")
    }
    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: root.gap
        spacing: root.gap
        RowLayout {
            Layout.fillWidth: true
            spacing: root.gap
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                UI.DesktopText {
                    Layout.fillWidth: true
                    text: root.label(root.spec.key)
                    font.family: root.tokens.fontFamily
                    font.pixelSize: root.tokens.terminalFontSize
                    color: root.colors.text
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    HoverHandler { id: helpHover }
                    UI.ThemeTooltip {
                        appearance: root.profile
                        visible: helpHover.hovered
                        text: root.spec.description
                    }
                }
                UI.DesktopText {
                    Layout.fillWidth: true
                    font.family: root.tokens.fontFamily
                    font.pixelSize: root.tokens.terminalFontSize
                    text: !root.valid ? "Invalid value" : root.current === null ? "Inherit on apply" : root.edited ? "Edited" : root.overridden ? "Override" : "Inherited"
                    color: root.valid ? root.colors.textMuted : root.colors.red
                }
            }
            Rectangle {
                visible: root.spec.kind === "color"
                Layout.preferredWidth: root.tokens.terminalFontSize * 2
                Layout.preferredHeight: width
                radius: root.tokens.radius
                color: root.current !== null && root.valid ? root.current : root.colors.surface
                border.color: root.colors.border
                border.width: 1
            }
            UI.Input {
                visible: root.spec.kind !== "boolean" && root.spec.kind !== "choice"
                appearance: root.profile
                Layout.preferredWidth: root.width * 0.30
                Layout.minimumWidth: 0
                invalidValue: !root.valid
                text: root.current === null ? "" : String(root.current ?? "")
                placeholderText: root.current === null ? "Inherit" : ""
                onTextEdited: root.valueEdited(text, root.spec.kind)
            }
            UI.Button {
                visible: root.spec.kind === "boolean"
                appearance: root.profile
                text: root.current === null ? "Inherit" : root.current ? "On" : "Off"
                checked: root.current === true
                onClicked: root.valueEdited(!(root.current ?? root.original), root.spec.kind)
            }
            UI.Button {
                visible: root.spec.kind === "choice"
                appearance: root.profile
                text: String(root.current ?? root.original ?? "Select")
                onClicked: choiceList.visible = !choiceList.visible
            }
            UI.Button {
                appearance: root.profile
                text: "Reset"
                enabled: root.enabled && (root.overridden || root.edited)
                onClicked: root.resetRequested()
            }
        }
        UI.Slider {
            visible: root.numeric
            Layout.fillWidth: true
            appearance: root.profile
            from: root.spec.exclusiveMinimum ? root.spec.step : root.spec.minimum ?? 0
            to: root.spec.maximum ?? 1
            stepSize: root.spec.step ?? 1
            value: root.numeric ? Safety.numericValue(root.spec, root.current, root.original) : 0
            onMoved: root.valueEdited(root.spec.kind === "integer" ? Math.round(value) : Number(value.toFixed(4)), root.spec.kind)
        }
        ListView {
            id: choiceList
            visible: false
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? Math.min(contentHeight, root.tokens.terminalFontSize * 8) : 0
            clip: true
            model: root.availableChoices
            delegate: UI.Button {
                required property string modelData
                width: ListView.view.width
                appearance: root.profile
                text: modelData
                onClicked: { root.valueEdited(modelData, root.spec.kind); choiceList.visible = false }
            }
        }
    }
}
