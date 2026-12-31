import QtQuick
import QtQuick.Layouts
import Quickshell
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
    property bool resetEnabled: true
    property var availableChoices: []
    property var choiceLabels: ({})
    property var swatches: ({})
    property bool wallpaperPreview: false
    property string liveHint: ""
    property bool expanded: false
    readonly property bool pickerHovered: !!choiceLoader.item && choiceLoader.item.pointerInside
    signal valueEdited(var value, string kind)
    signal resetRequested()
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property int gap: Math.max(2, Math.round(tokens.padding / 2))
    readonly property bool numeric: spec.kind === "integer" || spec.kind === "decimal"
    readonly property bool valid: Safety.validValue(spec, current)
    readonly property string control: spec.control ?? (numeric ? "slider" : spec.kind === "boolean" ? "switch" : spec.kind === "choice" ? "select" : spec.kind)
    readonly property real displayScale: spec.displayScale ?? 1
    readonly property var effective: current === null ? original : current
    readonly property real numericCurrent: numeric ? Safety.numericValue(spec, current, original) : 0
    height: content.implicitHeight + gap * 2
    radius: tokens.radius
    color: colors.surface
    function label(key) {
        return spec.label ?? (key.charAt(0).toUpperCase() + key.slice(1)).replace(/([a-z])([A-Z])/g, "$1 $2")
    }
    function stepBy(direction) {
        const n = Math.max(spec.exclusiveMinimum ? spec.step : spec.minimum, Math.min(spec.maximum, numericCurrent + direction * spec.step))
        valueEdited(Number(n.toFixed(4)), spec.kind)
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
                    UI.ThemeTooltip { appearance: root.profile; visible: helpHover.hovered; text: root.spec.description }
                }
                UI.DesktopText {
                    Layout.fillWidth: true
                    font.family: root.tokens.fontFamily
                    font.pixelSize: root.tokens.terminalFontSize
                    text: !root.valid ? "Invalid value" : root.current === null ? "Inherit on apply" : root.edited ? "Edited" : root.overridden ? "Override" : "Inherited"
                    color: root.valid ? root.colors.textMuted : root.colors.red
                }
            }
            UI.Button {
                visible: root.control === "color"
                appearance: root.profile
                text: "     Pick"
                Layout.preferredWidth: root.tokens.terminalFontSize * 6
                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 3
                    width: Math.min(parent.width/3, parent.height-6)
                    height: parent.height-6
                    radius: root.tokens.radius
                    color: root.valid && root.effective ? root.effective : root.colors.surface
                    border.color: root.colors.border
                    border.width: 1
                }
                onClicked: root.expanded = !root.expanded
            }
            UI.Button {
                visible: root.control === "stepper"
                appearance: root.profile
                text: "−"
                enabled: root.enabled && root.numericCurrent > root.spec.minimum
                onClicked: root.stepBy(-1)
            }
            UI.Input {
                visible: root.control === "text" || root.control === "color" || root.numeric
                appearance: root.profile
                Layout.preferredWidth: root.numeric ? root.tokens.terminalFontSize * 5.5 : root.width * 0.30
                Layout.minimumWidth: 0
                invalidValue: !root.valid
                text: root.numeric && root.valid ? String(Number((Number(root.effective)*root.displayScale).toFixed(4))) : String(root.effective ?? "")
                placeholderText: root.current === null ? "Inherit" : ""
                onTextEdited: {
                    const value = root.numeric && root.displayScale !== 1 && text.trim() !== "" && Number.isFinite(Number(text)) ? Number(text)/root.displayScale : text
                    root.valueEdited(value, root.spec.kind)
                }
            }
            UI.DesktopText {
                visible: root.numeric && !!root.spec.unit
                text: root.spec.unit ?? ""
                font.family: root.tokens.fontFamily
                font.pixelSize: root.tokens.terminalFontSize
                color: root.colors.textMuted
            }
            UI.Button {
                visible: root.control === "stepper"
                appearance: root.profile
                text: "+"
                enabled: root.enabled && root.numericCurrent < root.spec.maximum
                onClicked: root.stepBy(1)
            }
            UI.Toggle {
                visible: root.control === "switch"
                appearance: root.profile
                checked: root.effective === true
                onToggled: root.valueEdited(checked, root.spec.kind)
            }
            UI.Button {
                visible: root.control === "select"
                appearance: root.profile
                Layout.preferredWidth: root.width * 0.43
                Layout.minimumWidth: 0
                text: String(root.choiceLabels[root.effective] ?? root.effective ?? "Select") + "  ▾"
                onClicked: root.expanded = !root.expanded
            }
            UI.Button {
                appearance: root.profile
                text: "Reset"
                enabled: root.enabled && root.resetEnabled && root.current !== null && (root.overridden || root.edited)
                onClicked: root.resetRequested()
            }
        }
        UI.DesktopText {
            visible: !!root.liveHint
            Layout.fillWidth:true
            text:root.liveHint
            font.family:root.tokens.fontFamily; font.pixelSize:root.tokens.terminalFontSize
            color:root.colors.textMuted; wrapMode:Text.Wrap; elide:Text.ElideNone
        }
        UI.DesktopText {
            visible: root.spec.previewFont === true && root.control === "select"
            Layout.fillWidth: true
            text: "Aa Bb 0123456789 — The quick brown fox"
            font.family: String(root.effective ?? root.tokens.fontFamily)
            font.pixelSize: root.tokens.terminalFontSize + 2
            color: root.colors.text
        }
        Image {
            visible: root.wallpaperPreview && !!root.effective
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? Math.min(root.width*9/16, root.tokens.terminalFontSize*24) : 0
            source: visible ? "file://"+Quickshell.env("HOME")+"/.local/share/wallpapers/"+root.effective+".webp" : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            sourceSize.width: Math.ceil(root.width*2)
            clip: true
        }
        UI.Slider {
            visible: root.control === "slider"
            Layout.fillWidth: true
            appearance: root.profile
            from: root.spec.exclusiveMinimum ? root.spec.step : root.spec.minimum ?? 0
            to: root.spec.maximum ?? 1
            stepSize: root.spec.step ?? 1
            value: root.numericCurrent
            onMoved: root.valueEdited(root.spec.kind === "integer" ? Math.round(value) : Number(value.toFixed(4)), root.spec.kind)
        }
        Loader {
            id: choiceLoader
            active: root.expanded && root.control === "select"
            visible: active
            Layout.fillWidth: true
            sourceComponent: ChoicePicker {
                profile: root.profile
                options: root.availableChoices
                optionLabels: root.choiceLabels
                selected: root.effective
                fontPreview: root.spec.previewFont === true
                wallpaperPreview: root.wallpaperPreview
                onChosen: value => { root.valueEdited(value, root.spec.kind); root.expanded = false }
            }
        }
        Loader {
            active: root.expanded && root.control === "color"
            visible: active
            Layout.fillWidth: true
            sourceComponent: ColourPicker {
                profile: root.profile
                swatches: root.swatches
                selectedColour: root.valid && root.effective ? root.effective : root.colors.accent
                onChosen: value => root.valueEdited(value, root.spec.kind)
            }
        }
    }
}
