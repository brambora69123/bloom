import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.config

// A floating translucent pill/card over the wallpaper, with a soft shadow.
//
// Frosted glass: give it `backdrop` (Wallpaper.backdrop(screen)), the screen's size and its
// own position on the screen, and it shows the blurred wallpaper behind it, clipped to its
// rounded shape with smooth edges. That replaces KWin's blur for panels that sit on the
// wallpaper (bar, dock): KWin's blur area is a pixel mask, so its corners come out stepped.
Item {
    id: root

    property alias color: bg.color
    property real radius: height / 2
    property bool shadow: true
    default property alias content: bg.data

    property string backdrop: ""
    property size screenSize: Qt.size(0, 0)
    property point screenPos: Qt.point(0, 0)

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

    Loader {
        anchors.fill: parent
        active: root.backdrop !== "" && root.screenSize.width > 0
        sourceComponent: ClippingRectangle {
            radius: root.radius
            color: "transparent"
            Image {
                x: -root.screenPos.x
                y: -root.screenPos.y
                width: root.screenSize.width
                height: root.screenSize.height
                source: root.backdrop
                asynchronous: true
                smooth: true
                // The same small texture is shared by every pill in the window.
                cache: true
            }
        }
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: root.radius
        color: Theme.panel
    }
    // For pills blurred by KWin instead (pop-ups over windows): an opaque rim over the
    // stepped edge of KWin's blur area. See BlurShape.
    property real rim: 0
    Rectangle {
        anchors.fill: parent
        visible: root.rim > 0
        radius: root.radius
        color: "transparent"
        border.width: root.rim
        border.color: Qt.rgba(bg.color.r, bg.color.g, bg.color.b, 1)
    }
}
