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
        model:strip.widgets.filter(name => !!strip.components[name])
        Loader {
            required property string modelData
            readonly property string widgetZone:strip.zone
            readonly property var panelWindow:strip.panelWindow
            sourceComponent:strip.components[modelData]??null
            // Do not bind visibility to item.visible: effective child visibility
            // already depends on the Loader and its window.
            active:true
            visible:true
        }
    }
}
