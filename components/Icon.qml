import QtQuick
import qs.config

// Material Symbols Rounded glyph. `fill` animates between outlined (0) and filled (1).
Text {
    id: root

    property string icon: ""
    property real fill: 0
    property int size: 20
    property int weight: 450
    // Draw the glyph as vector outlines rather than a hinted bitmap: stays sharp when the icon
    // is scaled (app icons grow on hover). Hinted looks best for small, unscaled UI icons.
    property bool vector: false

    text: icon
    color: Theme.fgSurface
    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({
            "FILL": root.fill,
            "wght": root.weight,
            "opsz": Math.max(20, Math.min(48, root.size)),
            "GRAD": 0
        })
    renderType: vector ? Text.CurveRendering : Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on fill {
        Anim { spec: Motion.effects }
    }
}
