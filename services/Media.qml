pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The media player worth showing: whichever is playing, else the last one that played.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property MprisPlayer last: null
    readonly property MprisPlayer playingPlayer: players.find(p => p.isPlaying) ?? null
    readonly property MprisPlayer player: playingPlayer ?? (players.indexOf(last) >= 0 ? last : players[0] ?? null)
    onPlayingPlayerChanged: if (playingPlayer)
        last = playingPlayer

    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0

    function fmt(sec) {
        sec = Math.max(0, Math.floor(sec || 0));
        return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0");
    }

    // MPRIS doesn't push position updates; ask for them while something plays.
    Timer {
        running: root.playing
        interval: 1000
        repeat: true
        onTriggered: root.player?.positionChanged()
    }
}
