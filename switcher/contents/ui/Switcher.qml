import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import "Strings.js" as I18n   // Bloom's translations (scripts/i18n.py writes it)

// The switcher panel: a row of rounded window previews, each with Bloom's app icon and the
// window title. The selected one sits on a primary-coloured shape that morphs and springs as
// you move. Colours come from the KDE colour scheme, which Bloom generates from its palette.
FocusScope {
    id: root

    property var model: null
    property int currentIndex: 0
    property size screenSize: Qt.size(1920, 1080)
    property string iconDir: ""                    // Bloom's exported app icons (IconExporter)
    property Component thumbnail: null             // a KWin.WindowThumbnail, given a wId
    property var windowFor: id => null             // the KWin window behind an entry

    signal picked(int index)
    signal closed(int index)
    signal moved(int index)

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false
    readonly property color surface: Kirigami.Theme.backgroundColor
    readonly property color fgSurface: Kirigami.Theme.textColor
    readonly property color fgSurfaceVariant: Kirigami.Theme.disabledTextColor
    readonly property color primary: Kirigami.Theme.focusColor
    readonly property color primaryContainer: Kirigami.Theme.highlightColor
    readonly property color fgPrimaryContainer: Kirigami.Theme.highlightedTextColor
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    readonly property int count: list.count
    readonly property int pad: 22                  // panel padding
    readonly property int shadowPad: 40            // room for the shadow inside the window
    readonly property real maxWidth: screenSize.width * 0.92
    // Previews shrink to fit everything on one row, down to a minimum, then the row scrolls.
    readonly property real thumbH: Math.round(Math.max(120, Math.min(screenSize.height * 0.2,
        (maxWidth - 2 * pad - Math.max(0, count - 1) * list.spacing) / Math.max(1, count) / 1.7 - 16)))

    width: Math.min(Math.max(list.contentWidth, 240) + 2 * pad, maxWidth) + 2 * shadowPad
    height: thumbH + 64 + 2 * pad + 2 * shadowPad
    focus: true

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) {
            root.moved((root.currentIndex - 1 + root.count) % Math.max(1, root.count));
            e.accepted = true;
        } else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) {
            root.moved((root.currentIndex + 1) % Math.max(1, root.count));
            e.accepted = true;
        }
    }

    // Pops in, the way Bloom's panels open.
    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.shadowPad
        scale: 0.92
        opacity: 0
        Component.onCompleted: {
            scale = 1;
            opacity = 1;
        }
        Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        RectangularShadow {
            anchors.fill: panel
            radius: panel.radius
            blur: 36
            offset.y: 10
            color: Qt.rgba(0, 0, 0, 0.38)
        }
        Rectangle {
            id: panel
            anchors.fill: parent
            radius: 36
            color: root.alpha(root.surface, 0.97)
        }

        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: root.pad
            orientation: ListView.Horizontal
            spacing: 12
            interactive: false
            clip: true
            model: root.model
            currentIndex: root.currentIndex
            highlightMoveDuration: 260
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: width * 0.15
            preferredHighlightEnd: width * 0.85
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: card

                required property int index
                required property var model
                readonly property bool current: ListView.isCurrentItem
                readonly property var win: root.windowFor(model.windowId)
                readonly property real aspect: win && win.height > 0 ? win.width / win.height : 16 / 10
                readonly property real thumbW: Math.round(root.thumbH * Math.max(0.7, Math.min(2.0, aspect)))
                readonly property string cls: win ? String(win.resourceClass || "").toLowerCase() : ""

                width: thumbW + 16
                height: list.height

                // Selection: a soft primary shape that rounds out and grows when it lands here.
                Rectangle {
                    anchors.fill: parent
                    radius: card.current ? 28 : 18
                    color: card.current ? root.alpha(root.primaryContainer, 0.6)
                                        : area.containsMouse ? root.alpha(root.fgSurface, 0.06) : "transparent"
                    scale: card.current ? 1 : 0.94
                    Behavior on radius { NumberAnimation { duration: 360; easing.type: Easing.OutBack } }
                    Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                Column {
                    x: 8
                    y: 8
                    spacing: 10

                    Row {
                        spacing: 10
                        height: 30
                        Item {
                            width: 30
                            height: 30
                            Image {
                                id: bloomIcon
                                anchors.fill: parent
                                source: card.cls && root.iconDir ? root.iconDir + card.cls + ".png" : ""
                                cache: false
                                mipmap: true
                                smooth: true
                                visible: status === Image.Ready
                            }
                            Kirigami.Icon {
                                anchors.fill: parent
                                visible: bloomIcon.status !== Image.Ready
                                source: card.model.icon
                            }
                        }
                        Text {
                            width: card.thumbW - 40 - 30   // clear of the close button
                            anchors.verticalCenter: parent.verticalCenter
                            text: card.model.caption
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: "Google Sans Flex"
                            font.pixelSize: 14
                            font.weight: card.current ? Font.DemiBold : Font.Medium
                            color: card.current ? root.fgPrimaryContainer : root.fgSurface
                        }
                    }

                    // The preview, with rounded corners like Bloom's windows.
                    Item {
                        width: card.thumbW
                        height: root.thumbH
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: thumbMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }
                        Loader {
                            anchors.fill: parent
                            sourceComponent: root.thumbnail
                            onLoaded: item.wId = Qt.binding(() => card.model.windowId)
                        }
                    }
                }
                Rectangle {
                    id: thumbMask
                    width: card.thumbW
                    height: root.thumbH
                    radius: 16
                    visible: false
                    layer.enabled: true
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.picked(card.index)
                }

                // Close button on the selected or hovered preview.
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 2
                    anchors.rightMargin: 2
                    width: 34
                    height: 34
                    radius: closeArea.containsMouse ? 11 : 17
                    visible: card.model.closeable !== false
                    color: closeArea.containsMouse ? Kirigami.Theme.negativeTextColor : root.alpha(root.surface, 0.9)
                    scale: (card.current || area.containsMouse || closeArea.containsMouse) ? 1 : 0
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        font.variableAxes: ({ "FILL": 0, "wght": 600, "opsz": 20, "GRAD": 0 })
                        renderType: Text.NativeRendering
                        color: closeArea.containsMouse ? root.surface : root.fgSurface
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.closed(card.index)
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: I18n.tr("No open windows")
            font.family: "Google Sans Flex"
            font.pixelSize: 16
            color: root.fgSurfaceVariant
        }
    }
}
