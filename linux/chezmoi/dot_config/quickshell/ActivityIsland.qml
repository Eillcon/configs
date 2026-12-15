import QtQuick
import QtQuick.Layouts

RowLayout {
    id: island
    required property var theme
    property var settings: ({})
    property string idleLabel: ""
    property var activities: []
    property real availableWidth: 600
    signal requested(string action)
    spacing: Math.max(0,Math.min(12,Number(settings.spacing ?? 4)))
    readonly property bool showClock: settings.showClock !== false
    readonly property int maxPills: Math.max(1,Math.min(5,Number(settings.maxPills ?? 3)))
    readonly property var shown: {
        const items = activities.filter(a => settings[a.id] !== false);
        if (showClock) items.unshift({id:"clock", label:idleLabel, action:"calendar"});
        // Keep at least one item when space permits. Avoid obscuring the
        // workspace and status groups; the rest remain accessible by shortcut.
        let budget = availableWidth;
        const result = [];
        for (const item of items) {
            if (result.length >= maxPills || budget < 52) break;
            const max = Math.min(220,budget);
            const estimated = Math.max(52, Math.min(max, item.label.length * (theme.size * 0.82) + 20));
            result.push(Object.assign({},item,{limit:estimated}));
            budget -= estimated + spacing;
        }
        return result;
    }
    Repeater {
        model: island.shown
        delegate: Rectangle {
            id: pill
            required property var modelData
            Layout.preferredWidth: Math.min(modelData.limit, Math.max(44, caption.implicitWidth + 20))
            Layout.preferredHeight: Math.max(20, Math.min(36, Number(island.settings.height ?? 24)))
            radius: height / 2
            // The surrounding floating group already supplies the shared translucent background.
            color: modelData.transient ? island.theme.accent : "transparent"
            Behavior on color {
                enabled: !!island.theme.animationEnabled
                ColorAnimation { duration: Math.max(0, Math.min(500, Number(island.theme.animationDuration ?? 150))) }
            }
            border.width: activeFocus || pointer.containsMouse ? 1 : 0
            border.color: modelData.transient ? island.theme.background : island.theme.accent
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: modelData.label
            Accessible.onPressAction: island.requested(modelData.action)
            Keys.onReturnPressed: island.requested(modelData.action)
            Keys.onEnterPressed: island.requested(modelData.action)
            Keys.onSpacePressed: island.requested(modelData.action)
            Text {
                id: caption
                anchors { left:parent.left; right:parent.right; verticalCenter:parent.verticalCenter; margins:10 }
                horizontalAlignment:Text.AlignHCenter
                text: pill.modelData.label
                elide:Text.ElideRight
                textFormat:Text.PlainText
                color:pill.modelData.transient ? island.theme.background : island.theme.foreground
                font.family:island.theme.font
                font.pointSize:island.theme.size
            }
            MouseArea {
                id:pointer
                anchors.fill:parent
                hoverEnabled:true
                onClicked:island.requested(pill.modelData.action)
            }
        }
    }
}
