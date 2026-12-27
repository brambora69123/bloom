import QtQuick
import qs.config

// Text in Google Sans Flex. `wdth` widens headlines for the expressive look.
Text {
    property real wdth: 100
    property real rond: 0

    color: Theme.fgSurface
    font.family: Theme.font
    font.pixelSize: 14
    font.variableAxes: ({
            "wdth": wdth,
            "ROND": rond
        })
    renderType: Text.NativeRendering
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
