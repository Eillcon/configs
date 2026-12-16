import QtQuick
import QtQuick.Layouts

RowLayout {
    id:strip
    required property var widgets
    required property var components
    property string zone:"left"
    property var panelWindow: null
    spacing:4
    Repeater {
        model:strip.widgets
        Loader {
            required property string modelData
            readonly property string widgetZone:strip.zone
            readonly property var panelWindow:strip.panelWindow
            sourceComponent:strip.components[modelData]??null
            active:sourceComponent!==null
            visible:active && (item?.visible ?? false)
        }
    }
}
