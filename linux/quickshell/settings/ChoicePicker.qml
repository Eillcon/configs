import QtQuick
import QtQuick.Layouts
import "../components" as UI

ColumnLayout {
    id: root
    required property var profile
    property var options: []
    property var selected
    property bool fontPreview: false
    signal chosen(string value)
    readonly property bool pointerInside: wheelHover.hovered
    HoverHandler { id: wheelHover }
    readonly property var matches: options.filter(value => String(value).toLowerCase().includes(query.text.toLowerCase()))
    spacing: Math.max(2, Math.round(profile.style.padding / 2))
    UI.Input {
        id: query
        Layout.fillWidth: true
        appearance: root.profile
        placeholderText: "Search installed options"
        onTextEdited: choices.positionViewAtBeginning()
    }
    ListView {
        id: choices
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.profile.style.terminalFontSize * 16)
        model: root.matches
        clip: true
        spacing: root.spacing
        boundsBehavior: Flickable.StopAtBounds
        boundsMovement: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const delta = event.pixelDelta.y || event.angleDelta.y / 120 * 48
                choices.contentY = Math.max(0, Math.min(Math.max(0, choices.contentHeight - choices.height), choices.contentY - delta))
                event.accepted = true
            }
        }
        delegate: UI.Button {
            id: option
            required property string modelData
            width: ListView.view.width
            appearance: root.profile
            text: modelData
            alignment: Qt.AlignLeft
            checked: modelData === root.selected
            contentItem: UI.DesktopText {
                text: option.text
                font.family: root.fontPreview ? option.text : root.profile.style.fontFamily
                font.pixelSize: root.profile.style.terminalFontSize
                color: option.checked ? root.profile.colors.accentText : root.profile.colors.text
            }
            onClicked: root.chosen(modelData)
        }
    }
    UI.DesktopText {
        visible: root.matches.length === 0
        Layout.fillWidth: true
        text: root.options.length ? "No matching options" : "No compatible installed options found"
        font.family: root.profile.style.fontFamily
        font.pixelSize: root.profile.style.terminalFontSize
        color: root.profile.colors.textMuted
    }
}
