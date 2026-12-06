import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris

// Whatever is playing, wherever it is playing. MPRIS means this covers a
// browser tab, Spotify, a video player — anything that publishes controls.
ColumnLayout {
    id: media

    readonly property var players: Mpris.players.values
    // Prefer something actually playing; otherwise the first that exists, so
    // a paused player is still reachable.
    readonly property var player: {
        for (const candidate of players)
            if (candidate.isPlaying) return candidate;
        return players.length > 0 ? players[0] : null;
    }

    // Hidden when the player has nothing to show. A browser tab publishes MPRIS
    // controls with no metadata at all, and "Unknown track" with three bare
    // buttons was the weakest row in the panel.
    visible: player !== null && (player.trackTitle || "").length > 0
    spacing: 8

    component TransportButton: Rectangle {
        property string glyph: ""
        property bool enabled: true
        property bool primary: false
        signal triggered()
        width: primary ? 38 : 34; height: width
        radius: width / 2
        color: primary ? Theme.accent : "transparent"
        opacity: enabled ? 1 : 0.35
        Text {
            anchors.centerIn: parent
            text: parent.glyph
            font.family: Theme.fontIcon; font.pixelSize: parent.primary ? 14 : 15
            color: parent.primary ? Theme.base : Theme.textDim
        }
        StateLayer {
            enabled: parent.enabled
            onClicked: parent.triggered()
        }
    }

    Platter {
      Layout.fillWidth: true
      Layout.preferredHeight: 62
      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 10
        spacing: 10

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                text: media.player ? (media.player.trackTitle || "Unknown track") : ""
                color: Theme.text
                elide: Text.ElideRight
                font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                text: media.player
                    ? [media.player.trackArtist, media.player.identity]
                        .filter(part => part && part.length > 0).join(" · ")
                    : ""
                color: Theme.textDim
                elide: Text.ElideRight
                font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
            }
        }

        RowLayout {
            spacing: 4
            TransportButton {
                glyph: Icons.previous
                enabled: media.player ? media.player.canGoPrevious : false
                onTriggered: media.player.previous()
            }
            TransportButton {
                primary: true
                glyph: media.player && media.player.isPlaying ? Icons.pause : Icons.play
                enabled: media.player ? media.player.canTogglePlaying : false
                onTriggered: media.player.togglePlaying()
            }
            TransportButton {
                glyph: Icons.next
                enabled: media.player ? media.player.canGoNext : false
                onTriggered: media.player.next()
            }
        }
      }
    }
}
