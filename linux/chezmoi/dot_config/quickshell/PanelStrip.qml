import QtQuick
import QtQuick.Layouts

RowLayout {
    id:strip
    required property var widgets
    required property var components
    property string zone:"left"
    spacing:4
    Repeater {
        model:strip.widgets
        Loader {
            required property string modelData
            readonly property string widgetZone:strip.zone
            sourceComponent:strip.components[modelData]??null
            active:sourceComponent!==null
            visible:active
        }
    }
}
