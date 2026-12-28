import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

Rectangle {
    id: root

    readonly property var p: Media.player

    implicitHeight: 108
    radius: 24
    color: Theme.surfaceContainerHigh

    ClippingRectangle {
        id: art
        x: 12
        y: 12
        width: 56
        height: 56
        radius: 16
        color: Theme.tertiaryContainer

        MorphShape {
            anchors.centerIn: parent
            width: 34
            height: 34
            shape: "flower"
            color: Theme.alpha(Theme.fgTertiaryContainer, 0.25)
            visible: cover.status !== Image.Ready
            RotationAnimation on rotation {
                running: Media.playing && parent.visible
                from: 0
                to: 360
                duration: 14000
                loops: Animation.Infinite
            }
        }
        Image {
            id: cover
            anchors.fill: parent
            source: root.p?.trackArtUrl ?? ""
            sourceSize: Qt.size(112, 112)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Column {
        x: 80
        y: 15
        width: controls.x - x - 8
        spacing: 2
        Txt {
            width: parent.width
            text: root.p?.trackTitle || root.p?.identity || I18n.tr("Nothing playing")
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
        Txt {
            width: parent.width
            text: root.p?.trackArtist || root.p?.identity || ""
            font.pixelSize: 12
            color: Theme.fgSurfaceVariant
        }
    }

    Row {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 18
        spacing: 4
        IconButton {
            size: 36
            icon: "skip_previous"
            fill: 1
            color: "transparent"
            anchors.verticalCenter: parent.verticalCenter
            onClicked: root.p?.previous()
        }
        Item {
            width: Media.playing ? 60 : 44
            height: 44
            anchors.verticalCenter: parent.verticalCenter
            Behavior on width { Anim { spec: Motion.spatial } }
            scale: playArea.pressed ? 0.92 : 1
            Behavior on scale { Anim { spec: Motion.spatialFast } }
            Rectangle {
                id: playBg
                anchors.fill: parent
                radius: Media.playing ? 14 : 22
                color: Theme.primary
                Behavior on radius { Anim { spec: Motion.spatial } }
            }
            Icon {
                anchors.centerIn: parent
                icon: Media.playing ? "pause" : "play_arrow"
                fill: 1
                size: 22
                color: Theme.fgPrimary
            }
            StateLayer {
                id: playArea
                radius: playBg.radius
                tint: Theme.fgPrimary
                onClicked: root.p?.togglePlaying()
            }
        }
        IconButton {
            size: 36
            icon: "skip_next"
            fill: 1
            color: "transparent"
            anchors.verticalCenter: parent.verticalCenter
            onClicked: root.p?.next()
        }
    }

    Row {
        x: 14
        width: parent.width - 28
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        spacing: 10
        Txt {
            id: posText
            text: Media.fmt(root.p?.position)
            font.pixelSize: 11
            font.features: ({ "tnum": 1 })
            color: Theme.fgSurfaceVariant
            anchors.verticalCenter: parent.verticalCenter
        }
        WavyProgress {
            width: parent.width - posText.width - lenText.width - 20
            anchors.verticalCenter: parent.verticalCenter
            progress: Media.progress
            playing: Media.playing
            canSeek: root.p?.canSeek ?? false
            onSeek: f => {
                if (root.p)
                    root.p.position = f * root.p.length;
            }
        }
        Txt {
            id: lenText
            text: Media.fmt(root.p?.length)
            font.pixelSize: 11
            font.features: ({ "tnum": 1 })
            color: Theme.fgSurfaceVariant
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
