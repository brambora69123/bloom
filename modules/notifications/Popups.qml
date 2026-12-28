import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

// Notification pop-ups, just below the bar. Only active once Bloom owns notifications
// (i.e. when plasmashell is off). They drop in on a spring and time out after a while.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    visible: Notifs.active && Notifs.popups.length > 0
    anchors.top: true
    margins.top: 8
    // Sit below the bar without reserving space of our own (the default would push windows down).
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 420
    implicitHeight: Math.max(1, list.contentHeight + 20)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "bloom-notifications"

    BackgroundEffect.blurRegion: Config.s.blur ? blur : null
    Region {
        id: blur
        // One per card (at most 4 are shown), so the gaps between cards stay clear.
        BlurShape { target: list.count > 0 && list.contentHeight > 0 ? list.itemAtIndex(0) : null; cornerRadius: 28; inset: 2; offsetX: list.x; offsetY: list.y - list.contentY }
        BlurShape { target: list.count > 1 && list.contentHeight > 0 ? list.itemAtIndex(1) : null; cornerRadius: 28; inset: 2; offsetX: list.x; offsetY: list.y - list.contentY }
        BlurShape { target: list.count > 2 && list.contentHeight > 0 ? list.itemAtIndex(2) : null; cornerRadius: 28; inset: 2; offsetX: list.x; offsetY: list.y - list.contentY }
        BlurShape { target: list.count > 3 && list.contentHeight > 0 ? list.itemAtIndex(3) : null; cornerRadius: 28; inset: 2; offsetX: list.x; offsetY: list.y - list.contentY }
    }

    ListView {
        id: list
        x: 10
        width: parent.width - 20
        height: contentHeight
        spacing: 10
        interactive: false
        model: ScriptModel { values: Notifs.popups }

        add: Transition {
            ParallelAnimation {
                Anim { property: "opacity"; from: 0; to: 1; spec: Motion.effects }
                Anim { property: "scale"; from: 0.7; to: 1; spec: Motion.spatial }
            }
        }
        displaced: Transition {
            Anim { property: "y"; spec: Motion.spatial }
        }

        delegate: Item {
            id: card
            required property var modelData
            readonly property var n: modelData
            width: list.width
            height: body.implicitHeight + 32
            transformOrigin: Item.Top

            Timer {
                running: card.n && card.n.urgency !== NotificationUrgency.Critical && !hover.hovered
                interval: card.n && card.n.expireTimeout > 0 ? card.n.expireTimeout : 6000
                onTriggered: Notifs.dismiss(card.n)
            }

            Pill {
                anchors.fill: parent
                radius: 28
                rim: Config.s.blur ? 3.5 : 0
                color: Theme.panelStrong
            }
            // Click the notification to open it (under the buttons, which take their own clicks).
            StateLayer {
                radius: 28
                onClicked: Notifs.open(card.n)
            }
            HoverHandler {
                id: hover        // holds the time-out while the pointer is on the card
            }

            Row {
                id: body
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 14

                Item {
                    width: 44
                    height: 44
                    MorphShape {
                        anchors.fill: parent
                        shape: "cookie9"
                        color: Theme.primaryContainer
                        visible: !img.visible
                    }
                    IconImage {
                        id: appIcon
                        anchors.centerIn: parent
                        implicitSize: 26
                        visible: !img.visible && source != ""
                        source: card.n?.appIcon ? Quickshell.iconPath(card.n.appIcon, "dialog-information") : ""
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: !img.visible && !appIcon.visible
                        icon: "notifications"
                        fill: 1
                        color: Theme.fgPrimaryContainer
                    }
                    ClippingRectangle {
                        id: img
                        anchors.fill: parent
                        radius: 14
                        visible: (card.n?.image ?? "") !== ""
                        Image {
                            anchors.fill: parent
                            source: card.n?.image ?? ""
                            sourceSize: Qt.size(88, 88)
                            fillMode: Image.PreserveAspectCrop
                        }
                    }
                }

                Column {
                    width: parent.width - 44 - 14 - 32
                    spacing: 3
                    Txt {
                        width: parent.width
                        text: card.n?.appName ?? ""
                        font.pixelSize: 12
                        color: Theme.fgSurfaceVariant
                    }
                    Txt {
                        width: parent.width
                        text: card.n?.summary ?? ""
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Txt {
                        width: parent.width
                        visible: text.length > 0
                        text: card.n?.body ?? ""
                        textFormat: Text.StyledText
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        font.pixelSize: 13
                        color: Theme.fgSurfaceVariant
                    }
                    Row {
                        spacing: 8
                        topPadding: 6
                        visible: Notifs.actionsOf(card.n).length > 0
                        Repeater {
                            model: Notifs.actionsOf(card.n)
                            delegate: Item {
                                id: act
                                required property var modelData
                                width: Math.min(actText.implicitWidth, 260) + 28
                                height: 34
                                Rectangle {
                                    id: actBg
                                    anchors.fill: parent
                                    radius: actArea.containsMouse ? 10 : 17
                                    color: Theme.primary
                                    Behavior on radius { Anim { spec: Motion.spatialFast } }
                                }
                                Txt {
                                    id: actText
                                    anchors.centerIn: parent
                                    width: parent.width - 28
                                    horizontalAlignment: Text.AlignHCenter
                                    text: act.modelData.text
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: Theme.fgPrimary
                                }
                                StateLayer {
                                    id: actArea
                                    radius: actBg.radius
                                    tint: Theme.fgPrimary
                                    onClicked: act.modelData.invoke()
                                }
                            }
                        }
                    }
                }
            }

            IconButton {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                size: 30
                icon: "close"
                color: "transparent"
                onClicked: card.n?.dismiss()
            }
        }
    }
}
