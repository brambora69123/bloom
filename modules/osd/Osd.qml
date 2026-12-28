import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// On-screen display for volume, microphone, brightness and keyboard layout changes.
// It reacts to the changes themselves, so media keys, apps and Bloom's own controls all
// show it (except while quick settings is open, where the sliders already show it).
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    property string kind: ""         // "volume" | "mic" | "brightness" | "layout"
    property bool shown: false
    property bool armed: false        // ignore the initial values at startup

    visible: shown || hide.running
    anchors.bottom: true
    margins.bottom: 16
    implicitWidth: 340
    implicitHeight: 76
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "bloom-osd"

    BackgroundEffect.blurRegion: Config.s.blur && win.shown ? blur : null
    Region {
        id: blur
        BlurShape { target: card; cornerRadius: card.radius; inset: 2 }
    }

    function show(k) {
        if (!armed || Ui.qsOpen)
            return;
        kind = k;
        shown = true;
        linger.restart();
    }

    Timer {
        interval: 2500
        running: true
        onTriggered: win.armed = true
    }
    Timer {
        id: linger
        interval: 1600
        onTriggered: {
            win.shown = false;
            hide.restart();
        }
    }
    Timer {
        id: hide
        interval: Motion.spatial.duration + 60
    }

    Connections {
        target: Audio
        function onVolumeChanged() { win.show("volume"); }
        function onMutedChanged() { win.show("volume"); }
        function onMicMutedChanged() { win.show("mic"); }
    }
    Connections {
        target: Bridge
        function onBrightnessChanged() { win.show("brightness"); }
        function onLayoutSwitched() { win.show("layout"); }
    }

    readonly property real value: kind === "volume" ? (Audio.muted ? 0 : Audio.volume) : kind === "brightness" ? Bridge.brightness : kind === "mic" ? (Audio.micMuted ? 0 : 1) : 0
    readonly property string icon: kind === "volume" ? Audio.icon : kind === "brightness" ? "brightness_6" : kind === "mic" ? (Audio.micMuted ? "mic_off" : "mic") : "keyboard"
    readonly property string text: kind === "layout" ? (Bridge.layout?.name || Bridge.layout?.short || "") : kind === "mic" ? (Audio.micMuted ? I18n.tr("Microphone muted") : I18n.tr("Microphone on")) : Math.round(value * 100) + "%"

    Pill {
        id: card
        rim: Config.s.blur ? 3.5 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: 64
        y: win.shown ? 6 : 40
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.85
        color: Theme.panelStrong
        Behavior on y { Anim { spec: Motion.spatial } }
        Behavior on opacity { Anim { spec: Motion.effects } }
        Behavior on scale { Anim { spec: Motion.spatial } }

        Item {
            id: badge
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            height: 44
            MorphShape {
                anchors.fill: parent
                shape: win.kind === "mic" && Audio.micMuted ? "squircle" : win.kind === "layout" ? "cookie9" : "circle"
                color: Theme.primary
            }
            Icon {
                anchors.centerIn: parent
                icon: win.icon
                fill: 1
                color: Theme.fgPrimary
            }
        }

        // Level bar (Material Expressive: thick, with a stop dot).
        Item {
            id: bar
            visible: win.kind === "volume" || win.kind === "brightness"
            x: badge.x + badge.width + 16
            width: parent.width - x - 76
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                width: Math.max(8, win.value * parent.width - 4)
                height: parent.height
                topLeftRadius: 8
                bottomLeftRadius: 8
                topRightRadius: 3
                bottomRightRadius: 3
                color: Theme.primary
                Behavior on width { Anim { spec: Motion.spatialFast } }
            }
            Rectangle {
                x: win.value * parent.width + 4
                width: Math.max(0, parent.width - x)
                height: parent.height
                topRightRadius: 8
                bottomRightRadius: 8
                topLeftRadius: 3
                bottomLeftRadius: 3
                color: Theme.secondaryContainer
                Behavior on x { Anim { spec: Motion.spatialFast } }
            }
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            x: bar.visible ? parent.width - 72 : badge.x + badge.width + 16
            width: bar.visible ? 50 : parent.width - x - 20
            horizontalAlignment: bar.visible ? Text.AlignRight : Text.AlignLeft
            text: win.text
            font.pixelSize: bar.visible ? 15 : 17
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            wdth: bar.visible ? 100 : 110
        }
    }
}
