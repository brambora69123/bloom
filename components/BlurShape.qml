import QtQuick
import Quickshell

// The blur behind one rounded panel, for a window's BackgroundEffect.blurRegion.
//
// KWin's blur area is a pixel mask without antialiasing, in logical pixels: its rounded
// corners are steps, and Quickshell rounds the area outwards, so on bright wallpapers the
// steps poke past the panel's smooth edge. This keeps the blur 1 px inside the edge, where
// the panel covers it. (Not `item:` — Region only follows the item's own x/y, not a moving
// parent, so the geometry is given as numbers that update with the target.)
//
//     Region { BlurShape { target: pill; cornerRadius: pill.radius } }
Region {
    property Item target: null
    property real cornerRadius: 0
    property real offsetX: 0      // the target's parent position in the window, if not 0,0
    property real offsetY: 0
    property real inset: 1

    readonly property bool active: target !== null && target.visible && target.width > 2 * inset && target.height > 2 * inset
    readonly property real left: active ? offsetX + target.x : 0
    readonly property real top: active ? offsetY + target.y : 0

    x: active ? Math.ceil(left + inset) : 0
    y: active ? Math.ceil(top + inset) : 0
    width: active ? Math.max(0, Math.floor(left + target.width - inset) - x) : 0
    height: active ? Math.max(0, Math.floor(top + target.height - inset) - y) : 0
    radius: Math.max(0, Math.floor(cornerRadius - inset))
}
