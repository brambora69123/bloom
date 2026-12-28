import QtQuick
import qs.config

// Wheel and touchpad scrolling for Bloom's lists. Qt Quick's own wheel handling turns each
// notch into a tiny flick, which crawls on a high-DPI screen. Instead: a mouse-wheel notch
// glides a fixed distance (Settings → Motion → Scroll speed), and a touchpad moves 1:1.
//
// Put it inside the view and turn the view's own handling off:
//     ListView { id: list; interactive: false; WheelScroll { flickable: list } }
WheelHandler {
    id: root

    required property Flickable flickable
    readonly property real step: 120 * Config.s.scrollSpeed   // logical px per notch
    property real dest: 0

    target: null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

    function clamp(y) {
        const f = flickable;
        const top = f.originY - f.topMargin;
        return Math.max(top, Math.min(y, top + Math.max(0, f.contentHeight + f.topMargin + f.bottomMargin - f.height)));
    }

    onWheel: e => {
        const f = flickable;
        if (!f)
            return;
        const dy = e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x;
        if (e.phase === Qt.NoScrollPhase && dy !== 0) {
            // A mouse wheel (including high-resolution wheels, which send fractions of 120).
            dest = clamp((glide.running ? dest : f.contentY) - dy / 120 * step);
            glide.to = dest;
            glide.restart();
        } else {
            // A touchpad: follow the fingers; the compositor already adds kinetic scrolling.
            glide.stop();
            const px = e.pixelDelta.y !== 0 ? e.pixelDelta.y : dy / 8;
            f.contentY = clamp(f.contentY - px);
        }
        e.accepted = true;
    }

    // (WheelHandler has no default property, so the animation lives in a property.)
    property NumberAnimation glide: NumberAnimation {
        target: root.flickable
        property: "contentY"
        duration: 260
        easing.type: Easing.OutCubic
    }
}
