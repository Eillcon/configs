import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

ColumnLayout {
    id: media
    required property var theme
    property var chosen: null
    property bool compact:false
    property real position: 0
    readonly property real duration: player?.length ?? 0
    Timer { interval:1000;repeat:true;running:!!media.player&&media.visible;triggeredOnStart:true;onTriggered:media.position=media.player?.position??0 }
    function timeLabel(seconds) {const n=Math.max(0,Math.floor(seconds));return Math.floor(n/60)+":"+String(n%60).padStart(2,"0");}
    readonly property var players: Array.from(Mpris.players.values)
    readonly property var player: players.find(p => p === chosen)
        ?? players.find(p => p.playbackState === MprisPlaybackState.Playing) ?? players[0] ?? null
    property var lyrics: ({text:"",lines:[]})
    property string lyricRequest: ""
    property string lyricInFlight: ""
    property real trackPosition: 0
    readonly property string trackKey: JSON.stringify([player?.trackArtist??"",player?.trackTitle??""])
    function loadLyrics() {
        lyrics=({text:"",lines:[]}); lyricRequest=trackKey;
        if (!compact && !lyricWorker.running && player) {
            lyricInFlight=lyricRequest;
            lyricWorker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action","lyrics"].concat(JSON.parse(lyricRequest));
            lyricWorker.running=true;
        }
    }
    onTrackKeyChanged: if (ready) loadLyrics()
    property bool ready:false
    Component.onCompleted: {ready=true;loadLyrics()}
    Process {
        id:lyricWorker
        stdout:StdioCollector { id:lyricOutput }
        onExited: {
            if (media.lyricInFlight===media.lyricRequest) {
                try { media.lyrics=JSON.parse(JSON.parse(lyricOutput.text).message); } catch(e) { media.lyrics=({text:"",lines:[]}); }
            } else Qt.callLater(media.loadLyrics);
        }
    }
    Timer {
        running:!!media.player && media.visible && (media.lyrics.lines??[]).length>0
        repeat:true; interval:500; triggeredOnStart:true
        onTriggered:media.trackPosition=media.player?.position??0
    }
    readonly property var currentLyric: (lyrics.lines??[]).filter(l=>l.at<=trackPosition).slice(-1)[0]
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
                BarButton {theme:media.theme;visible:!media.compact;label:media.player?.loopState===MprisLoopState.Track?"Repeat track":media.player?.loopState===MprisLoopState.Playlist?"Repeat all":"Repeat off";enabled:(media.player?.loopSupported??false)&&(media.player?.canControl??false);onClicked:media.player.loopState=(media.player.loopState+1)%3}
            }
        }
    }
    Text {
        Layout.fillWidth:true
        visible:!!text && !media.compact
        text:media.currentLyric?.text??media.lyrics.text??""
        color:media.theme.foreground; font.family:media.theme.font; font.pointSize:media.theme.size
        textFormat:Text.PlainText; wrapMode:Text.Wrap
    }
    RowLayout {
        Layout.fillWidth:true
        visible:!!media.player && media.duration>0
        Text {text:media.timeLabel(media.position);color:media.theme.muted;font.family:media.theme.font}
        Rectangle {
            Layout.fillWidth:true;Layout.preferredHeight:6;radius:3;color:media.theme.surface
            Rectangle {height:parent.height;width:parent.width*Math.max(0,Math.min(1,media.position/Math.max(1,media.duration)));radius:3;color:media.theme.accent}
            MouseArea {anchors.fill:parent;enabled:media.player?.canSeek??false;onClicked:mouse=>media.player.position=media.duration*Math.max(0,Math.min(1,mouse.x/width))}
        }
        Text {text:media.timeLabel(media.duration);color:media.theme.muted;font.family:media.theme.font}
    }
    Item { Layout.fillHeight: true }
}
