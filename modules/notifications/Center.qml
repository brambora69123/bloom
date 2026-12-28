import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Notification centre with a calendar. Grows out of the clock pill.
Column {
    id: root

    spacing: 14
    width: 420

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    property date month: new Date(clock.date.getFullYear(), clock.date.getMonth(), 1)
    Component.onCompleted: Notifs.unread = 0

    // ---- big date
    Item {
        width: parent.width
        height: 64
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Txt {
                text: I18n.date(clock.date, "dddd")
                font.pixelSize: 15
                font.weight: Font.Medium
                color: Theme.primary
            }
            Txt {
                text: I18n.date(clock.date, I18n.tr("d MMMM", "Qt date format: day and month (e.g. 28 December)"))
                font.pixelSize: 30
                font.weight: Font.Bold
                wdth: 118
                rond: 100
            }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            IconButton {
                icon: "chevron_left"
                color: "transparent"
                onClicked: root.month = new Date(root.month.getFullYear(), root.month.getMonth() - 1, 1)
            }
            IconButton {
                icon: "chevron_right"
                color: "transparent"
                onClicked: root.month = new Date(root.month.getFullYear(), root.month.getMonth() + 1, 1)
            }
        }
    }

    // ---- calendar
    Rectangle {
        width: parent.width
        height: cal.implicitHeight + 24
        radius: 24
        color: Theme.surfaceContainerHigh

        Column {
            id: cal
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 2

            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: I18n.tr("%1 %2", "calendar heading: %1 is the month's name (standalone form), %2 the year").arg(I18n.locale.standaloneMonthName(root.month.getMonth())).arg(root.month.getFullYear())
                font.pixelSize: 14
                font.weight: Font.DemiBold
                bottomPadding: 6
            }
            Row {
                Repeater {
                    model: 7
                    delegate: Txt {
                        required property int index
                        width: cal.width / 7
                        horizontalAlignment: Text.AlignHCenter
                        text: I18n.locale.dayName((index + 1) % 7, Locale.NarrowFormat)
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.fgSurfaceVariant
                    }
                }
            }
            Grid {
                columns: 7
                readonly property int offset: (root.month.getDay() + 6) % 7   // Monday first
                readonly property int days: new Date(root.month.getFullYear(), root.month.getMonth() + 1, 0).getDate()
                Repeater {
                    model: 42
                    delegate: Item {
                        id: day
                        required property int index
                        readonly property int n: index - parent.offset + 1
                        readonly property bool inMonth: n >= 1 && n <= parent.days
                        readonly property bool today: inMonth && n === clock.date.getDate() && root.month.getMonth() === clock.date.getMonth() && root.month.getFullYear() === clock.date.getFullYear()
                        visible: index < 35 || parent.offset + parent.days > 35
                        width: cal.width / 7
                        height: 38
                        MorphShape {
                            anchors.centerIn: parent
                            width: 34
                            height: 34
                            visible: day.today
                            shape: "cookie9"
                            color: Theme.primary
                        }
                        Txt {
                            anchors.centerIn: parent
                            text: day.inMonth ? day.n : ""
                            font.pixelSize: 13
                            font.weight: day.today ? Font.Bold : Font.Normal
                            color: day.today ? Theme.fgPrimary : Theme.fgSurface
                        }
                    }
                }
            }
        }
    }

    // ---- notifications
    Item {
        width: parent.width
        height: 36
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("Notifications")
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            IconButton {
                size: 34
                icon: "do_not_disturb_on"
                fill: Config.s.dnd ? 1 : 0
                color: Config.s.dnd ? Theme.primary : Theme.surfaceContainerHighest
                iconColor: Config.s.dnd ? Theme.fgPrimary : Theme.fgSurfaceVariant
                onClicked: Bridge.setDnd(!Config.s.dnd)
            }
            Item {
                visible: Notifs.history.length > 0
                width: clearText.implicitWidth + 24
                height: 34
                Rectangle {
                    id: clearBg
                    anchors.fill: parent
                    radius: clearArea.containsMouse ? 10 : 17
                    color: Theme.secondaryContainer
                    Behavior on radius { Anim { spec: Motion.spatialFast } }
                }
                Txt {
                    id: clearText
                    anchors.centerIn: parent
                    text: I18n.tr("Clear all")
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Theme.fgSecondaryContainer
                }
                StateLayer {
                    id: clearArea
                    radius: clearBg.radius
                    onClicked: Notifs.clearAll()
                }
            }
        }
    }

    Item {
        width: parent.width
        height: Math.min(list.contentHeight, 380)
        visible: Notifs.history.length > 0
        ListView {
            id: list
            anchors.fill: parent
            clip: true
            spacing: 8
            model: ScriptModel { values: Notifs.history }
            boundsBehavior: Flickable.StopAtBounds
            interactive: false
            WheelScroll { flickable: list }
            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property var n: modelData
                width: list.width
                height: body.implicitHeight + 28
                radius: 20
                color: Theme.surfaceContainerHigh

                // Click to open it (its default action, or its app).
                StateLayer {
                    radius: card.radius
                    onClicked: Notifs.open(card.n)
                }

                Row {
                    id: body
                    x: 14
                    y: 14
                    width: parent.width - 28
                    spacing: 12
                    Item {
                        width: 36
                        height: 36
                        MorphShape {
                            anchors.fill: parent
                            shape: Shapes.forKey(card.n?.appName ?? "")
                            color: Theme.primaryContainer
                        }
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: 22
                            source: card.n?.appIcon ? Quickshell.iconPath(card.n.appIcon, "dialog-information") : ""
                            visible: source != ""
                        }
                    }
                    Column {
                        width: parent.width - 48 - 30
                        spacing: 2
                        Row {
                            spacing: 6
                            Txt { text: card.n?.appName ?? ""; font.pixelSize: 12; color: Theme.fgSurfaceVariant }
                            Txt { text: "· " + Notifs.timeOf(card.n); font.pixelSize: 12; color: Theme.fgSurfaceVariant }
                        }
                        Txt {
                            width: parent.width
                            text: card.n?.summary ?? ""
                            font.pixelSize: 14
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
                        Flow {
                            width: parent.width
                            spacing: 8
                            topPadding: 6
                            visible: Notifs.actionsOf(card.n).length > 0
                            Repeater {
                                model: Notifs.actionsOf(card.n)
                                delegate: Item {
                                    id: act
                                    required property var modelData
                                    width: Math.min(actText.implicitWidth, 300) + 28
                                    height: 32
                                    Rectangle {
                                        id: actBg
                                        anchors.fill: parent
                                        radius: actArea.containsMouse ? 10 : 16
                                        color: Theme.secondaryContainer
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
                                        color: Theme.fgSecondaryContainer
                                    }
                                    StateLayer {
                                        id: actArea
                                        radius: actBg.radius
                                        tint: Theme.fgSecondaryContainer
                                        onClicked: {
                                            act.modelData.invoke();
                                            Ui.closePopups();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                IconButton {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    size: 28
                    icon: "close"
                    color: "transparent"
                    onClicked: card.n?.dismiss()
                }
            }
        }
    }

    Rectangle {
        width: parent.width
        height: 96
        radius: 24
        visible: Notifs.history.length === 0
        color: Theme.surfaceContainerHigh
        Column {
            anchors.centerIn: parent
            spacing: 6
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                icon: Notifs.active ? "notifications_off" : "info"
                size: 26
                color: Theme.fgSurfaceVariant
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Notifs.active ? I18n.tr("You're all caught up") : I18n.tr("Plasma is handling notifications while it runs")
                font.pixelSize: 13
                color: Theme.fgSurfaceVariant
            }
        }
    }
}
