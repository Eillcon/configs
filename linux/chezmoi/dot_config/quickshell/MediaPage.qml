import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris

ColumnLayout {
    id: media
    required property var theme
    property var chosen: null
    readonly property var players: Array.from(Mpris.players.values)
    readonly property var player: players.find(p => p === chosen)
        ?? players.find(p => p.playbackState === MprisPlaybackState.Playing) ?? players[0] ?? null
    spacing: 8
    Text {
        Layout.fillWidth: true
        text: media.player ? media.player.identity : qsTr("No MPRIS media players")
        color: media.theme.accent; font.family: media.theme.font; font.pointSize: media.theme.size + 1
    }
    Flow {
        Layout.fillWidth: true; spacing: 4
        Repeater {
            model: media.players
            BarButton {
                required property var modelData
                theme: media.theme; label: modelData.identity
                selected: modelData === media.player
                onClicked: media.chosen = modelData
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: !!media.player
        Image {
            Layout.preferredWidth: 96; Layout.preferredHeight: 96
            source: String(media.player?.trackArtUrl ?? "").startsWith("file:") ? media.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop; asynchronous: true
        }
        ColumnLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: media.player?.trackTitle ?? ""; wrapMode: Text.Wrap; color: media.theme.foreground; font.family: media.theme.font; font.pointSize: media.theme.size + 2 }
            Text { Layout.fillWidth: true; text: media.player?.trackArtist ?? ""; wrapMode: Text.Wrap; color: media.theme.muted; font.family: media.theme.font; font.pointSize: media.theme.size }
            RowLayout {
                BarButton { theme: media.theme; label: "Previous"; enabled: media.player?.canGoPrevious ?? false; onClicked: media.player.previous() }
                BarButton { theme: media.theme; label: media.player?.playbackState === MprisPlaybackState.Playing ? "Pause" : "Play"; enabled: media.player?.canTogglePlaying ?? false; onClicked: media.player.togglePlaying() }
                BarButton { theme: media.theme; label: "Next"; enabled: media.player?.canGoNext ?? false; onClicked: media.player.next() }
                BarButton { theme: media.theme; label: media.player?.shuffle ? "Shuffle on" : "Shuffle off"; enabled: (media.player?.shuffleSupported ?? false) && (media.player?.canControl ?? false); onClicked: media.player.shuffle = !media.player.shuffle }
            }
        }
    }
    Item { Layout.fillHeight: true }
}
