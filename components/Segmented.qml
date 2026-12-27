import QtQuick
import qs.config

// Material 3 Expressive connected button group: the selected segment becomes a full pill.
Row {
    id: root

    property var options: []          // [{ value, label }]
    property var current
    signal selected(var value)

    spacing: 2

    Repeater {
        model: root.options
        delegate: Item {
            id: seg
            required property var modelData
            required property int index
            readonly property bool sel: modelData.value === root.current
            readonly property bool first: index === 0
            readonly property bool last: index === root.options.length - 1
            width: label.implicitWidth + 28
            height: 36

            Rectangle {
                id: bg
                anchors.fill: parent
                readonly property real outer: 18
                readonly property real inner: seg.sel ? 18 : area.pressed ? 10 : 6
                topLeftRadius: seg.first || seg.sel ? outer : inner
                bottomLeftRadius: seg.first || seg.sel ? outer : inner
                topRightRadius: seg.last || seg.sel ? outer : inner
                bottomRightRadius: seg.last || seg.sel ? outer : inner
                color: seg.sel ? Theme.primary : Theme.surfaceContainerHighest
                Behavior on topLeftRadius { Anim { spec: Motion.spatialFast } }
                Behavior on bottomLeftRadius { Anim { spec: Motion.spatialFast } }
                Behavior on topRightRadius { Anim { spec: Motion.spatialFast } }
                Behavior on bottomRightRadius { Anim { spec: Motion.spatialFast } }
                Behavior on color { CAnim {} }
            }
            Txt {
                id: label
                anchors.centerIn: parent
                text: seg.modelData.label
                font.pixelSize: 13
                font.weight: Font.Medium
                color: seg.sel ? Theme.fgPrimary : Theme.fgSurfaceVariant
            }
            StateLayer {
                id: area
                topLeftRadius: bg.topLeftRadius
                topRightRadius: bg.topRightRadius
                bottomLeftRadius: bg.bottomLeftRadius
                bottomRightRadius: bg.bottomRightRadius
                onClicked: root.selected(seg.modelData.value)
            }
        }
    }
}
