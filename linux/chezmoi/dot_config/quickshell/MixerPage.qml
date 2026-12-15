import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell.Services.Pipewire

ColumnLayout {
    id: mixer
    required property var theme
    readonly property var streams: Array.from(Pipewire.nodes.values).filter(n => n.isStream && n.audio !== null)
    PwObjectTracker { objects: mixer.streams }
    Text { Layout.fillWidth: true; text: mixer.streams.length ? qsTr("Application audio streams") : qsTr("No active audio streams"); color: mixer.theme.accent; font.family: mixer.theme.font; font.pointSize: mixer.theme.size }
    Repeater {
        model: mixer.streams
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: modelData.description || modelData.name; elide: Text.ElideRight; color: mixer.theme.foreground; font.family: mixer.theme.font; font.pointSize: mixer.theme.size }
            BarButton { theme: mixer.theme; label: "−"; enabled: modelData.ready; onClicked: modelData.audio.volume = Math.max(0, modelData.audio.volume - .05) }
            Text { text: Math.round((modelData.audio?.volume ?? 0)*100)+"%"; color: mixer.theme.muted }
            BarButton { theme: mixer.theme; label: "+"; enabled: modelData.ready; onClicked: modelData.audio.volume = Math.min(1, modelData.audio.volume + .05) }
            BarButton { theme: mixer.theme; label: modelData.audio?.muted ? "Unmute" : "Mute"; enabled: modelData.ready; onClicked: modelData.audio.muted = !modelData.audio.muted }
        }
    }
    Rectangle {Layout.fillWidth:true;Layout.preferredHeight:1;color:mixer.theme.surface}
    BarButton {theme:mixer.theme;label:routeLoader.active?"Hide routing":"Show routing";onClicked:routeLoader.active=!routeLoader.active}
    Loader {id:routeLoader;active:false;visible:active;Layout.fillWidth:true;sourceComponent:AudioRoutes{theme:mixer.theme}}
    Item { Layout.fillHeight: true }
}
