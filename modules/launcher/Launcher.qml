import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// App launcher content: search field + app grid. Type to filter, arrows to move,
// Enter to launch, right-click an app to pin it to the dock.
FocusScope {
    id: root

    property bool active: false
    readonly property int columns: 6
    readonly property var settingsEntry: ({
            id: "bloom-settings",
            name: I18n.tr("Bloom Settings"),
            icon: "preferences-desktop-theme",
            bloom: true
        })
    readonly property var results: {
        const q = input.text.trim().toLowerCase();
        const r = Apps.search(q);
        const words = ("bloom settings appearance wallpaper theme " + I18n.tr("Bloom Settings") + " " + I18n.tr("appearance wallpaper theme", "search words that find Bloom Settings in the launcher, lowercase")).toLowerCase();
        return q && words.indexOf(q) >= 0 ? [settingsEntry].concat(r) : r;
    }

    implicitHeight: col.implicitHeight

    onActiveChanged: {
        if (active) {
            input.text = "";
            grid.currentIndex = 0;
            grid.positionViewAtBeginning();
            input.forceActiveFocus();
        }
    }

    function launch(e) {
        if (!e)
            return;
        Ui.closePopups();
        if (e.bloom)
            Ui.openSettings();
        else
            Apps.launch(e);
    }

    Column {
        id: col
        width: parent.width
        spacing: 0

        Rectangle {
            width: parent.width
            height: 54
            radius: 27
            color: Theme.surfaceContainerHighest

            Icon {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                icon: "search"
                size: 22
                color: Theme.fgSurfaceVariant
            }
            TextInput {
                id: input
                x: 54
                width: parent.width - 74
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.fgSurface
                selectionColor: Theme.primary
                selectedTextColor: Theme.fgPrimary
                font.family: Theme.font
                font.pixelSize: 16
                clip: true
                focus: true
                onTextChanged: grid.currentIndex = 0
                Keys.onDownPressed: grid.moveCurrentIndexDown()
                Keys.onUpPressed: grid.moveCurrentIndexUp()
                Keys.onTabPressed: grid.moveCurrentIndexRight()
                Keys.onBacktabPressed: grid.moveCurrentIndexLeft()
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Right && cursorPosition === text.length) {
                        grid.moveCurrentIndexRight();
                        e.accepted = true;
                    } else if (e.key === Qt.Key_Left && cursorPosition === 0) {
                        grid.moveCurrentIndexLeft();
                        e.accepted = true;
                    }
                }
                Keys.onReturnPressed: root.launch(root.results[grid.currentIndex])
                Keys.onEnterPressed: root.launch(root.results[grid.currentIndex])
                Keys.onEscapePressed: Ui.appMenu ? Ui.closeAppMenu() : Ui.closePopups()

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text.length === 0
                    text: I18n.tr("Search apps")
                    font.pixelSize: 16
                    color: Theme.fgSurfaceVariant
                }
            }
        }

        Item {
            width: parent.width
            height: 44
            Txt {
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 3
                text: input.text ? I18n.trn("%n result", "%n results", root.results.length) : I18n.tr("All apps")
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
            Txt {
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 3
                text: I18n.tr("Right-click for options")
                font.pixelSize: 12
                color: Theme.fgSurfaceVariant
            }
        }

        GridView {
            id: grid
            width: parent.width
            height: cellHeight * 4
            cellWidth: width / root.columns
            cellHeight: 104
            clip: true
            model: root.results
            keyNavigationWraps: false
            boundsBehavior: Flickable.StopAtBounds
            interactive: false
            WheelScroll { flickable: grid }
            highlightFollowsCurrentItem: true
            highlightMoveDuration: 0
            highlight: Rectangle {
                radius: 22
                color: Theme.secondaryContainer
                visible: input.text.length > 0
            }

            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight

                // Staggered entrance each time the launcher opens.
                opacity: root.active ? 1 : 0
                transform: Translate {
                    y: root.active ? 0 : 16
                    Behavior on y { Anim { spec: Motion.spatial } }
                }
                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation { duration: root.active ? Math.min(cell.index, 24) * 10 : 0 }
                        Anim { spec: Motion.effects }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 22
                    color: Theme.fgSurface
                    opacity: area.containsMouse ? 0.07 : 0
                    Behavior on opacity { Anim { spec: Motion.effectsFast } }
                }
                AppIcon {
                    id: icon
                    width: 56
                    height: 56
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 12
                    entry: cell.modelData.bloom ? null : cell.modelData
                    fallbackIcon: cell.modelData.icon ?? ""
                    hovered: area.containsMouse
                    scale: area.pressed ? 0.9 : area.containsMouse ? 1.08 : 1
                    Behavior on scale { Anim { spec: Motion.spatialFast } }
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 76
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.modelData.name
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                Rectangle {
                    visible: !cell.modelData.bloom && Apps.isPinned(cell.modelData.id)
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.primary
                    anchors.right: icon.right
                    anchors.top: icon.top
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => {
                        if (m.button === Qt.RightButton) {
                            if (cell.modelData.bloom)
                                return;
                            const p = mapToItem(null, m.x, m.y);
                            Ui.openAppMenu({
                                entry: cell.modelData,
                                windows: Bridge.windows.filter(w => Apps.keyForWindow(w) === cell.modelData.id).map(w => ({ id: w.id, title: w.title, active: w.active })),
                                screen: QsWindow.window?.screen?.name ?? "",
                                from: "launcher",
                                x: Math.round(p.x),
                                y: Math.round(p.y)
                            });
                        } else {
                            root.launch(cell.modelData);
                        }
                    }
                }
            }
        }

        Txt {
            width: parent.width
            height: 60
            visible: root.results.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: I18n.tr("No apps match “%1”").arg(input.text)
            color: Theme.fgSurfaceVariant
            font.pixelSize: 14
        }
    }
}
