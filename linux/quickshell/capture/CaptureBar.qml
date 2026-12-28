import QtQuick
import "../core"
import "../components" as UI

Rectangle {
    id: root
    required property var capture
    readonly property var appearance: Settings.componentStyle("capture")
    readonly property var tokens: appearance.style
    readonly property var colors: appearance.colors
    readonly property int gap: Math.max(2, Math.round(tokens.padding / 3))
    readonly property int buttonSize: Math.round(tokens.terminalFontSize * 2.5)
    readonly property int inset: Math.max(4, Math.round(tokens.padding / 2))
    property Item hoveredButton: null
    implicitWidth: row.implicitWidth + 2 * inset
    implicitHeight: buttonSize + 2 * inset
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: Qt.alpha(colors.background, tokens.backgroundOpacity)
    border.color: colors.border
    border.width: tokens.borderWidth
    MouseArea { anchors.fill: parent }
    component Segment: Rectangle {
        id: segment
        required property var option
        required property bool selected
        signal activated()
        width: root.buttonSize
        height: width
        radius: Math.min(height / 2, Settings.componentStyle("hover").style.radius)
        color: selected ? root.colors.accent : pointer.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
        Text {
            anchors.centerIn: parent
            text: segment.option.icon
            font.family: root.tokens.fontMono
            font.pixelSize: Math.round(root.tokens.terminalFontSize * 1.4)
            font.weight: segment.selected ? Font.DemiBold : Font.Normal
            color: segment.selected ? root.colors.accentText : pointer.containsMouse ? root.colors.text : root.colors.textMuted
        }
        Accessible.name: option.label
        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: segment.activated()
            onContainsMouseChanged: {
                if (containsMouse) root.hoveredButton = segment
                else if (root.hoveredButton === segment) root.hoveredButton = null
            }
        }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.gap * 2
        Row {
            spacing: root.gap
            Repeater {
                model: [{id:"region",label:"Region",icon:"󰩭"},{id:"window",label:"Window",icon:"󰣆"},{id:"screen",label:"Screen",icon:"󰍹"}]
                Segment {
                    required property var modelData
                    option: modelData
                    selected: root.capture.shape === option.id
                    onActivated: root.capture.setShape(option.id)
                }
            }
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(1, root.tokens.borderWidth)
            height: Math.round(root.buttonSize * 0.6)
            color: root.colors.border
        }
        Row {
            spacing: root.gap
            Repeater {
                model: [{id:"photo",label:"Photo",icon:"󰄀"},{id:"video",label:"Video",icon:"󰕧"}]
                Segment {
                    required property var modelData
                    option: modelData
                    selected: root.capture.kind === option.id
                    onActivated: root.capture.setKind(option.id)
                }
            }
        }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(1, root.tokens.borderWidth); height: Math.round(root.buttonSize * 0.6); color: root.colors.border }
        Row {
            spacing: root.gap
            Repeater {
                model: root.capture.kind === "video" ? [{id:"mute",label:"No audio",icon:"󰖁"},{id:"sound",label:"Audio",icon:"󰕾"}] : [{id:"file",label:"Save",icon:"󰆓"},{id:"clipboard",label:"Copy",icon:"󰆏"},{id:"editor",label:"Annotate",icon:"󰏫"},{id:"text",label:"Read text",icon:"󱄽"}].filter(x => root.capture.offers(x.id))
                Segment {
                    required property var modelData
                    option: modelData
                    selected: root.capture.kind === "video" ? (root.capture.audio ? "sound" : "mute") === option.id : root.capture.to === option.id
                    onActivated: { if (root.capture.kind === "video") root.capture.audio = option.id === "sound"; else root.capture.to = option.id }
                }
            }
        }
        Rectangle { visible: root.capture.kind === "video"; anchors.verticalCenter: parent.verticalCenter; width: Math.max(1, root.tokens.borderWidth); height: Math.round(root.buttonSize * 0.6); color: root.colors.border }
        Row {
            visible: root.capture.kind === "video"
            spacing: root.gap
            Repeater {
                model: [{id:"file",label:"Save",icon:"󰆓"},{id:"clipboard",label:"Save and copy",icon:"󰆏"}]
                Segment {
                    required property var modelData
                    option: modelData
                    selected: root.capture.to === option.id
                    onActivated: root.capture.to = option.id
                }
            }
        }
    }
    UI.ThemeTooltip {
        parent: root.hoveredButton || root
        visible: root.hoveredButton !== null
        text: root.hoveredButton ? root.hoveredButton.option.label : ""
        y: -height - root.inset
    }
}
