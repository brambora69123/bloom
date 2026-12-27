import QtQuick
import QtQuick.Effects
import qs.config

// A floating translucent pill/card over the wallpaper, with a soft shadow.
Item {
    id: root

    property alias color: bg.color
    property real radius: height / 2
    property bool shadow: true
    default property alias content: bg.data

    RectangularShadow {
        anchors.fill: bg
        visible: root.shadow
        radius: root.radius
        blur: 18
        spread: 0
        offset.y: 4
        color: Qt.rgba(0, 0, 0, 0.22)
        cached: true
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: root.radius
        color: Theme.panel
    }
}
