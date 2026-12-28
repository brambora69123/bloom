import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// Quick settings content. Lives inside a MorphContainer that grows out of the status pill.
Column {
    id: root

    spacing: 12

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ---- header
    Item {
        width: parent.width
        height: 44

        Item {
            id: avatar
            width: 42
            height: 42
            anchors.verticalCenter: parent.verticalCenter
            MorphShape {
                anchors.fill: parent
                shape: "cookie9"
                color: Theme.tertiaryContainer
                visible: face.status !== Image.Ready
            }
            Icon {
                anchors.centerIn: parent
                icon: "person"
                fill: 1
                color: Theme.fgTertiaryContainer
                visible: face.status !== Image.Ready
            }
            ShapedImage {
                id: faceShape
                anchors.fill: parent
                shape: "cookie9"
                source: face.status === Image.Ready ? face.source : ""
                visible: face.status === Image.Ready
            }
            FileView {
                id: faceFile
                path: Config.home + "/.face"
                printErrors: false
                property bool exists: false
                onLoaded: exists = true
            }
            Image {
                id: face
                visible: false
                source: faceFile.exists ? "file://" + Config.home + "/.face" : ""
                sourceSize: Qt.size(84, 84)
                asynchronous: true
            }
        }
        Column {
            x: 54
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Txt {
                readonly property int h: clock.date.getHours()
                text: h < 5 ? I18n.tr("Good night") : h < 12 ? I18n.tr("Good morning") : h < 18 ? I18n.tr("Good afternoon") : I18n.tr("Good evening")
                font.pixelSize: 16
                font.weight: Font.DemiBold
                wdth: 108
            }
            Txt {
                text: I18n.date(clock.date, I18n.tr("dddd d MMMM", "Qt date format: weekday, day, month (e.g. Monday 28 December)"))
                font.pixelSize: 12
                color: Theme.fgSurfaceVariant
            }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            IconButton {
                icon: "tune"
                onClicked: Ui.openSettings()
            }
            IconButton {
                icon: "power_settings_new"
                onClicked: Ui.openPower("")
            }
        }
    }

    // ---- tiles
    Grid {
        width: parent.width
        columns: 2
        spacing: 8
        readonly property real cell: (width - spacing) / 2

        Tile {
            width: parent.cell
            icon: Net.icon
            label: Net.label
            sub: Net.status
            on: Net.connected
            onClicked: Net.toggle()
            onSecondaryClicked: Net.openSettings()
        }
        Tile {
            width: parent.cell
            icon: Bt.icon
            label: I18n.tr("Bluetooth")
            sub: Bt.status
            on: Bt.enabled
            onClicked: Bt.toggle()
            onSecondaryClicked: Bt.openSettings()
        }
        Tile {
            width: parent.cell
            icon: "dark_mode"
            label: I18n.tr("Dark theme")
            sub: Config.s.dark ? I18n.tr("On") : I18n.tr("Off")
            on: Config.s.dark
            onClicked: Config.s.dark = !Config.s.dark
        }
        Tile {
            width: parent.cell
            icon: "do_not_disturb_on"
            label: I18n.tr("Do not disturb")
            sub: Config.s.dnd ? I18n.tr("On") : I18n.tr("Off")
            on: Config.s.dnd
            onClicked: Bridge.setDnd(!Config.s.dnd)
        }
        Tile {
            width: parent.cell
            icon: "coffee"
            label: I18n.tr("Caffeine")
            sub: Ui.caffeine ? I18n.tr("Keeping awake") : I18n.tr("Off")
            on: Ui.caffeine
            onClicked: Ui.caffeine = !Ui.caffeine
        }
        Tile {
            width: parent.cell
            icon: Audio.micMuted ? "mic_off" : "mic"
            label: I18n.tr("Microphone")
            sub: Audio.micMuted ? I18n.tr("Muted") : I18n.tr("Available")
            on: !Audio.micMuted
            onClicked: Audio.toggleMic()
        }
    }

    // ---- sliders
    Column {
        width: parent.width
        spacing: 8
        M3Slider {
            width: parent.width
            icon: Audio.icon
            value: Audio.volume
            onMoved: v => Audio.setVolume(v)
            onIconClicked: Audio.toggleMute()
        }
        M3Slider {
            width: parent.width
            visible: Bridge.brightnessAvailable
            icon: "brightness_6"
            value: Bridge.brightness
            onMoved: v => Bridge.setBrightness(v)
        }
    }

    MediaCard {
        width: parent.width
        visible: Media.player !== null
    }

    // ---- wallpapers
    Column {
        width: parent.width
        spacing: 8
        visible: Wallpaper.list.length > 0

        Item {
            width: parent.width
            height: 26
            Txt {
                text: I18n.tr("Wallpaper")
                font.pixelSize: 13
                font.weight: Font.Medium
                color: Theme.fgSurfaceVariant
                anchors.verticalCenter: parent.verticalCenter
            }
            Item {
                anchors.right: parent.right
                width: more.implicitWidth + 20
                height: 26
                Txt {
                    id: more
                    anchors.centerIn: parent
                    text: I18n.tr("Wallpaper & style")
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Theme.primary
                }
                StateLayer {
                    radius: 13
                    tint: Theme.primary
                    onClicked: Ui.openSettings()
                }
            }
        }

        Row {
            id: thumbs
            width: parent.width
            readonly property var shapes: ["cookie9", "clover4", "squircle", "sunny", "flower"]
            readonly property var picks: {
                const l = Wallpaper.list, cur = Wallpaper.current;
                const i = Math.max(0, l.indexOf(cur));
                const out = [cur];
                for (let k = 1; out.length < 5 && k < l.length; k++)
                    out.push(l[(i + k) % l.length]);
                return out;
            }
            spacing: (width - 5 * 50) / 4

            Repeater {
                model: thumbs.picks
                delegate: Item {
                    id: t
                    required property string modelData
                    required property int index
                    readonly property bool sel: modelData === Wallpaper.current
                    width: 50
                    height: 50

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 3
                        border.color: Theme.primary
                        opacity: t.sel ? 1 : 0
                        scale: t.sel ? 1 : 0.6
                        Behavior on opacity { Anim { spec: Motion.effects } }
                        Behavior on scale { Anim { spec: Motion.spatial } }
                    }
                    ShapedImage {
                        anchors.fill: parent
                        source: t.modelData ? "file://" + t.modelData : ""
                        shape: t.sel ? "circle" : thumbs.shapes[t.index % 5]
                        scale: t.sel ? 0.76 : wpArea.containsMouse ? 1.06 : 1
                        spin: wpArea.containsMouse && !t.sel ? 12 : 0
                        Behavior on scale { Anim { spec: Motion.spatial } }
                        Behavior on spin { Anim { spec: Motion.spatial } }
                    }
                    MouseArea {
                        id: wpArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Wallpaper.set(t.modelData)
                    }
                }
            }
        }
    }
}
