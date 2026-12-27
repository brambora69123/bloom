import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services

// An app icon sitting on its own Material Expressive shape. With "themed icons" on, the
// icon is tinted with the wallpaper colours (like Android's themed icons).
Item {
    id: root

    property var entry: null
    property string fallbackIcon: ""
    property string key: entry?.id ?? fallbackIcon
    property bool hovered: false
    property string baseShape: Shapes.forKey(key)
    property string hoverShape: baseShape === "squircle" ? "cookie9" : "squircle"

    readonly property int tone: {
        let h = 7;
        for (let i = 0; i < key.length; i++)
            h = (h * 17 + key.charCodeAt(i)) >>> 0;
        return h % 3;
    }
    readonly property bool themed: Config.s.themedIcons
    readonly property color container: !themed ? Theme.surfaceContainerHighest : [Theme.primaryContainer, Theme.secondaryContainer, Theme.tertiaryContainer][tone]
    readonly property color fgContainer: [Theme.fgPrimaryContainer, Theme.fgSecondaryContainer, Theme.fgTertiaryContainer][tone]

    MorphShape {
        anchors.fill: parent
        shape: root.hovered ? root.hoverShape : root.baseShape
        color: root.container
        rotation: root.hovered ? 18 : 0
        Behavior on rotation { Anim { spec: Motion.spatial } }
    }

    IconImage {
        id: img
        anchors.centerIn: parent
        implicitSize: Math.round(root.width * 0.6)
        source: Apps.icon(root.entry, root.fallbackIcon)
        asynchronous: true
        visible: !root.themed
    }
    MultiEffect {
        anchors.fill: img
        source: img
        visible: root.themed
        colorization: 1.0
        colorizationColor: root.fgContainer
        brightness: 0.1
    }
}
