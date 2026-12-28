import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// Clipboard history (Meta+V). Type to filter, arrows to move, Enter to paste-ready
// (copies the entry back to the clipboard).
FocusScope {
    id: root

    property bool active: false
    readonly property var results: {
        const q = input.text.trim().toLowerCase();
        return q ? Clipboard.entries.filter(e => e.text.toLowerCase().includes(q)) : Clipboard.entries;
    }

    implicitHeight: col.implicitHeight
    onActiveChanged: if (active) {
        input.text = "";
        Clipboard.refresh();
        list.currentIndex = 0;
        input.forceActiveFocus();
    }

    function pick(e) {
        if (!e)
            return;
        Clipboard.copy(e);
        Ui.closePopups();
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        Row {
            width: parent.width
            spacing: 10
            Rectangle {
                width: parent.width - clear.width - 10
                height: 50
                radius: 25
                color: Theme.surfaceContainerHighest
                Icon {
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "content_paste_search"
                    color: Theme.fgSurfaceVariant
                }
                TextInput {
                    id: input
                    x: 50
                    width: parent.width - 66
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.fgSurface
                    font.family: Theme.font
                    font.pixelSize: 15
                    clip: true
                    focus: true
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.fgPrimary
                    onTextChanged: list.currentIndex = 0
                    Keys.onDownPressed: list.incrementCurrentIndex()
                    Keys.onUpPressed: list.decrementCurrentIndex()
                    Keys.onReturnPressed: root.pick(root.results[list.currentIndex])
                    Keys.onEnterPressed: root.pick(root.results[list.currentIndex])
                    Keys.onEscapePressed: Ui.closePopups()
                    Keys.onDeletePressed: e => {
                        if (text.length === 0 && root.results[list.currentIndex]) {
                            Clipboard.remove(root.results[list.currentIndex]);
                            e.accepted = true;
                        } else {
                            e.accepted = false;
                        }
                    }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text.length === 0
                        text: I18n.tr("Search clipboard history")
                        font.pixelSize: 15
                        color: Theme.fgSurfaceVariant
                    }
                }
            }
            IconButton {
                id: clear
                size: 50
                icon: "delete_sweep"
                anchors.verticalCenter: parent.verticalCenter
                onClicked: Clipboard.clear()
            }
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, 440)
            clip: true
            spacing: 6
            model: root.results
            boundsBehavior: Flickable.StopAtBounds
            interactive: false
            WheelScroll { flickable: list }
            highlightMoveDuration: 0
            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool current: ListView.isCurrentItem
                width: list.width
                height: modelData.image ? 96 : Math.min(textItem.implicitHeight, 60) + 24

                Rectangle {
                    anchors.fill: parent
                    radius: entry.current ? 22 : 16
                    color: entry.current ? Theme.secondaryContainer : Theme.surfaceContainerHigh
                    Behavior on radius { Anim { spec: Motion.spatialFast } }
                    Behavior on color { CAnim {} }
                }
                Txt {
                    id: textItem
                    visible: !entry.modelData.image
                    x: 16
                    y: 12
                    width: parent.width - 64
                    text: entry.modelData.text
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    textFormat: Text.PlainText
                    font.pixelSize: 13
                    color: entry.current ? Theme.fgSecondaryContainer : Theme.fgSurface
                }
                Row {
                    visible: !!entry.modelData.image
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14
                    Rectangle {
                        width: 112
                        height: 72
                        radius: 12
                        clip: true
                        color: Theme.surfaceContainerHighest
                        Image {
                            id: thumb
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(224, 144)
                            asynchronous: true
                        }
                    }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Image · %1", "a copied image; %1 is its size").arg(entry.modelData.size)
                        font.pixelSize: 13
                        color: Theme.fgSurfaceVariant
                    }
                }
                Process {
                    running: !!entry.modelData.image
                    command: entry.modelData.image ? Clipboard.thumbCommand(entry.modelData) : []
                    stdout: StdioCollector {
                        onStreamFinished: if (text)
                            thumb.source = "file://" + text
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: list.currentIndex = entry.index
                    onClicked: root.pick(entry.modelData)
                }
                IconButton {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    size: 30
                    icon: "close"
                    color: "transparent"
                    visible: entry.current
                    onClicked: Clipboard.remove(entry.modelData)
                }
            }
        }

        Txt {
            width: parent.width
            height: 80
            visible: root.results.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: Clipboard.loading ? "" : input.text ? I18n.tr("Nothing matches") : I18n.tr("Copy something and it shows up here")
            color: Theme.fgSurfaceVariant
            font.pixelSize: 14
        }
    }
}
