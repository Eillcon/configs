import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: control
    required property var tokens
    required property var colors
    implicitHeight: Math.max(32, tokens.terminalFontSize + 2 * tokens.padding)
    font.family: tokens.fontFamily
    font.pixelSize: Math.max(11, tokens.terminalFontSize)
    leftPadding: tokens.padding
    rightPadding: tokens.padding + 14
    hoverEnabled: true
    background: Rectangle {
        radius: control.tokens.radius
        color: control.hovered || control.activeFocus || control.popup.visible ? control.colors.surfaceHover : "transparent"
        border.width: control.activeFocus ? Math.max(1, control.tokens.borderWidth) : 0
        border.color: control.colors.accent
    }
    indicator: Text {
        x: control.width - control.rightPadding + 2
        anchors.verticalCenter: parent.verticalCenter
        text: "⌄"
        color: control.colors.textMuted
    }
    contentItem: TextField {
        text: control.editable ? control.editText : control.displayText
        enabled: control.editable
        readOnly: !control.editable || control.down
        autoScroll: control.editable
        selectByMouse: control.editable
        inputMethodHints: control.inputMethodHints
        validator: control.validator
        font: control.font
        color: control.colors.text
        selectionColor: control.colors.accent
        selectedTextColor: control.colors.accentText
        verticalAlignment: TextInput.AlignVCenter
        padding: 0
        background: null
    }
    delegate: ItemDelegate {
        required property int index
        required property var model
        width: control.width
        height: control.implicitHeight
        highlighted: control.highlightedIndex === index
        contentItem: Text {
            text: control.textRole ? model[control.textRole] : model.modelData
            font: control.font
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            color: control.colors.text
        }
        background: Rectangle {
            radius: control.tokens.radius
            color: parent.highlighted || parent.hovered ? control.colors.surfaceHover : "transparent"
        }
    }
    popup: Popup {
        y: -height - 4
        width: control.width
        implicitHeight: Math.min(contentItem.implicitHeight + 2 * padding, 280)
        padding: Math.max(1, control.tokens.borderWidth)
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
        }
        background: Rectangle {
            color: control.colors.surface
            radius: control.tokens.radius
            border.width: control.tokens.borderWidth
            border.color: control.colors.border
        }
    }
}
